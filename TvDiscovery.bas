B4A=true
Group=Network
ModulesStructureVersion=1
Type=Class
Version=9.85
@EndOfDesignText@
'TvDiscovery - finds Android TVs on the local Wi-Fi network. Three methods run in parallel:
'  1. Port scan: ADB port (default 5555) on every address of the local /24 subnet.
'  2. mDNS (Bonjour / zeroconf): ADB, wireless debugging (Android 11+) and the official
'     Android TV Remote service (_androidtvremote2).
'  3. SSDP (UPnP / DLNA): reads each device's friendly name.
'Takes about 4 seconds. Works in B4A and B4J.
'
'Usage:
'  discovery.Initialize(Me, "Discovery")
'  discovery.Scan(5555)
'  Sub Discovery_DeviceFound (Device As TvDevice)
'      If discovery.HasService(Device, discovery.SERVICE_ADB) Then ...
'  Sub Discovery_ScanCompleted (Count As Int)
'
'Android: the manifest needs INTERNET, CHANGE_WIFI_MULTICAST_STATE (mDNS) and
'SetApplicationAttribute(android:usesCleartextTraffic, "true") (friendly name over HTTP).
'Hold a Wi-Fi MulticastLock while scanning to receive all mDNS answers.
#Event: DeviceFound (Device As TvDevice)
#Event: ScanCompleted (Count As Int)

Sub Class_Globals
	'Service names used in TvDevice.Services ("name:port,name:port")
	Public Const SERVICE_ADB As String = "adb"              'ADB over TCP (usually 5555) - supported
	Public Const SERVICE_ADB_TLS As String = "adb-tls"      'Wireless debugging (Android 11+), needs pairing
	Public Const SERVICE_ADB_PAIRING As String = "adb-pair" 'Wireless debugging pairing port
	Public Const SERVICE_ATV_REMOTE As String = "atv"       'Android TV Remote v2 (port 6466), needs pairing

	Private mCallBack As Object
	Private mEventName As String
	Private native As JavaObject
	Private mScanning As Boolean
End Sub

Public Sub Initialize (Callback As Object, EventName As String)
	mCallBack = Callback
	mEventName = EventName
	native = Me
End Sub

Public Sub Scan (AdbPort As Int)
	If mScanning Then Return
	mScanning = True
	native.RunMethod("discover", Array(AdbPort))
End Sub

Public Sub getIsScanning As Boolean
	Return mScanning
End Sub

'IPv4 address of this device on the local network (empty if not connected).
Public Sub LocalIp As String
	Dim ip As Object = native.RunMethod("localIp", Null)
	If ip = Null Then Return ""
	Return ip
End Sub

'True if the device offers the service (see SERVICE_ constants).
Public Sub HasService (Device As TvDevice, Service As String) As Boolean
	Return ServicePort(Device, Service) > 0
End Sub

'Port of the service, or 0 if the device does not offer it.
Public Sub ServicePort (Device As TvDevice, Service As String) As Int
	If Device.Services = Null Or Device.Services = "" Then Return 0
	For Each item As String In Regex.Split(",", Device.Services)
		Dim parts() As String = Regex.Split(":", item)
		If parts.Length = 2 And parts(0) = Service Then Return parts(1)
	Next
	Return 0
End Sub

Private Sub Disc_Found (Ip As String, Name As String, Services As String)
	Dim d As TvDevice = TvStore.CreateDevice(Ip, Name)
	d.Services = Services
	Dim adbPort As Int = ServicePort(d, SERVICE_ADB)
	If adbPort > 0 Then d.Port = adbPort
	CallSub2(mCallBack, mEventName & "_DeviceFound", d)
End Sub

Private Sub Disc_Done (Count As Int)
	mScanning = False
	CallSub2(mCallBack, mEventName & "_ScanCompleted", Count)
End Sub

#If JAVA
import java.io.*;
import java.net.*;
import java.util.*;
import java.util.concurrent.*;
import java.util.regex.*;

private static final String[][] MDNS_SERVICES = {
	{"_adb._tcp.local", "adb"},
	{"_adb-tls-connect._tcp.local", "adb-tls"},
	{"_adb-tls-pairing._tcp.local", "adb-pair"},
	{"_androidtvremote2._tcp.local", "atv"}
};

private void discEvent(String name, Object... params) {
	ba.raiseEventFromDifferentThread(this, null, 0, name, false, params);
}

// ip -> (service -> port), ip -> name
private static final class Found {
	final Map<String, Map<String, Integer>> services = new ConcurrentHashMap<String, Map<String, Integer>>();
	final Map<String, String> names = new ConcurrentHashMap<String, String>();
	synchronized void add(String ip, String service, int port) {
		Map<String, Integer> m = services.get(ip);
		if (m == null) { m = new ConcurrentHashMap<String, Integer>(); services.put(ip, m); }
		m.put(service, port);
	}
}

public void discover(final int adbPort) {
	new Thread(new Runnable() { public void run() {
		try {
			final String local = localIp();
			if (local == null) { discEvent("disc_done", 0); return; }
			final String prefix = local.substring(0, local.lastIndexOf('.') + 1);
			final Found found = new Found();

			final Map<String, String> locations = new ConcurrentHashMap<String, String>();
			Thread ssdp = new Thread(new Runnable() { public void run() { ssdpSearch(locations); }});
			Thread mdns = new Thread(new Runnable() { public void run() { mdnsSearch(found); }});
			ssdp.start();
			mdns.start();

			ExecutorService pool = Executors.newFixedThreadPool(64);
			for (int i = 1; i < 255; i++) {
				final String ip = prefix + i;
				if (ip.equals(local)) continue;
				pool.execute(new Runnable() { public void run() {
					Socket s = new Socket();
					try { s.connect(new InetSocketAddress(ip, adbPort), 600); found.add(ip, "adb", adbPort); }
					catch (Exception e) { }
					finally { try { s.close(); } catch (Exception e) { } }
				}});
			}
			pool.shutdown();
			pool.awaitTermination(20, TimeUnit.SECONDS);
			ssdp.join(5000);
			mdns.join(5000);

			List<String> ips = new ArrayList<String>(found.services.keySet());
			ips.remove(local);
			Collections.sort(ips, new Comparator<String>() {
				public int compare(String a, String b) { return lastOctet(a) - lastOctet(b); }
			});
			for (String ip : ips) {
				String name = "";
				String loc = locations.get(ip);
				if (loc != null) name = friendlyName(loc);
				if (name.length() == 0 && found.names.containsKey(ip)) name = found.names.get(ip);
				StringBuilder sb = new StringBuilder();
				for (Map.Entry<String, Integer> e : found.services.get(ip).entrySet()) {
					if (sb.length() > 0) sb.append(',');
					sb.append(e.getKey()).append(':').append(e.getValue());
				}
				discEvent("disc_found", ip, name, sb.toString());
			}
			discEvent("disc_done", ips.size());
		} catch (Exception e) {
			discEvent("disc_done", 0);
		}
	}}).start();
}

private static int lastOctet(String ip) {
	try { return Integer.parseInt(ip.substring(ip.lastIndexOf('.') + 1)); } catch (Exception e) { return 0; }
}

// Prefers Wi-Fi / Ethernet interfaces over mobile data.
public static String localIp() {
	try {
		String fallback = null;
		Enumeration<NetworkInterface> en = NetworkInterface.getNetworkInterfaces();
		while (en.hasMoreElements()) {
			NetworkInterface ni = en.nextElement();
			if (!ni.isUp() || ni.isLoopback()) continue;
			String nm = ni.getName().toLowerCase();
			for (Enumeration<InetAddress> a = ni.getInetAddresses(); a.hasMoreElements();) {
				InetAddress ad = a.nextElement();
				if (ad instanceof Inet4Address && ad.isSiteLocalAddress()) {
					if (nm.startsWith("wlan") || nm.startsWith("eth") || nm.startsWith("en")) return ad.getHostAddress();
					if (fallback == null) fallback = ad.getHostAddress();
				}
			}
		}
		return fallback;
	} catch (Exception e) {
		return null;
	}
}

// ---------- SSDP ----------

// Collects ip -> description URL (LOCATION header) from SSDP replies.
private static void ssdpSearch(Map<String, String> out) {
	DatagramSocket ds = null;
	try {
		ds = new DatagramSocket();
		ds.setSoTimeout(500);
		String msg = "M-SEARCH * HTTP/1.1\r\nHOST: 239.255.255.250:1900\r\nMAN: \"ssdp:discover\"\r\nMX: 2\r\nST: ssdp:all\r\n\r\n";
		byte[] b = msg.getBytes("UTF-8");
		InetAddress group = InetAddress.getByName("239.255.255.250");
		for (int i = 0; i < 2; i++) ds.send(new DatagramPacket(b, b.length, group, 1900));
		long end = System.currentTimeMillis() + 3000;
		byte[] buf = new byte[2048];
		while (System.currentTimeMillis() < end) {
			DatagramPacket p = new DatagramPacket(buf, buf.length);
			try { ds.receive(p); } catch (SocketTimeoutException t) { continue; }
			String ip = p.getAddress().getHostAddress();
			String r = new String(p.getData(), 0, p.getLength(), "UTF-8");
			for (String line : r.split("\r\n")) {
				if (line.toLowerCase().startsWith("location:") && !out.containsKey(ip)) {
					out.put(ip, line.substring(9).trim());
				}
			}
		}
	} catch (Exception e) {
	} finally {
		if (ds != null) ds.close();
	}
}

// Reads <friendlyName> from the UPnP device description (removes a trailing "_DMR").
private static String friendlyName(String location) {
	try {
		HttpURLConnection c = (HttpURLConnection) new URL(location).openConnection();
		c.setConnectTimeout(1500);
		c.setReadTimeout(1500);
		InputStream in = c.getInputStream();
		ByteArrayOutputStream bo = new ByteArrayOutputStream();
		byte[] b = new byte[4096];
		int n;
		while ((n = in.read(b)) > 0) bo.write(b, 0, n);
		in.close();
		Matcher m = Pattern.compile("<friendlyName>(.*?)</friendlyName>", Pattern.DOTALL).matcher(bo.toString("UTF-8"));
		if (m.find()) return m.group(1).trim().replaceAll("(?i)[_ -]*DMR$", "");
	} catch (Exception e) { }
	return "";
}

// ---------- mDNS ----------

// Sends PTR queries for the services above and collects SRV / A answers.
private static void mdnsSearch(Found found) {
	DatagramSocket ds = null;
	try {
		InetAddress group = InetAddress.getByName("224.0.0.251");
		try {
			MulticastSocket ms = new MulticastSocket(null);
			ms.setReuseAddress(true);
			ms.bind(new InetSocketAddress(5353));
			ms.joinGroup(group);
			ds = ms;
		} catch (Exception e) {
			ds = new DatagramSocket(); // unicast answers only (QU bit)
		}
		ds.setSoTimeout(400);
		byte[] query = mdnsQuery();
		for (int i = 0; i < 2; i++) ds.send(new DatagramPacket(query, query.length, group, 5353));

		Map<String, String> instanceService = new HashMap<String, String>(); // instance -> service label
		Map<String, Object[]> srv = new HashMap<String, Object[]>();         // instance -> {port, target, sourceIp}
		Map<String, String> hosts = new HashMap<String, String>();            // target -> ip
		long end = System.currentTimeMillis() + 3000;
		byte[] buf = new byte[9000];
		while (System.currentTimeMillis() < end) {
			DatagramPacket p = new DatagramPacket(buf, buf.length);
			try { ds.receive(p); } catch (SocketTimeoutException t) { continue; }
			try { mdnsParse(p.getData(), p.getLength(), p.getAddress().getHostAddress(), instanceService, srv, hosts); }
			catch (Exception ignore) { }
		}
		for (Map.Entry<String, Object[]> e : srv.entrySet()) {
			String instance = e.getKey();
			String label = instanceService.get(instance);
			if (label == null) label = mdnsLabelFor(instance);
			if (label == null) continue;
			Object[] v = e.getValue();
			String ip = hosts.get((String) v[1]);
			if (ip == null) ip = (String) v[2];
			found.add(ip, label, (Integer) v[0]);
			if (label.equals("atv")) {
				int dot = instance.indexOf("._");
				if (dot > 0) found.names.put(ip, instance.substring(0, dot));
			}
		}
	} catch (Exception e) {
	} finally {
		if (ds != null) ds.close();
	}
}

private static String mdnsLabelFor(String instance) {
	String lower = instance.toLowerCase();
	for (String[] s : MDNS_SERVICES) if (lower.endsWith(s[0])) return s[1];
	return null;
}

private static byte[] mdnsQuery() throws IOException {
	ByteArrayOutputStream bo = new ByteArrayOutputStream();
	DataOutputStream out = new DataOutputStream(bo);
	out.writeShort(0); out.writeShort(0);            // id, flags
	out.writeShort(MDNS_SERVICES.length);            // questions
	out.writeShort(0); out.writeShort(0); out.writeShort(0);
	for (String[] s : MDNS_SERVICES) {
		for (String label : s[0].split("\\.")) {
			byte[] b = label.getBytes("UTF-8");
			out.writeByte(b.length);
			out.write(b);
		}
		out.writeByte(0);
		out.writeShort(12);                          // PTR
		out.writeShort(0x8001);                      // QU + IN
	}
	return bo.toByteArray();
}

private static void mdnsParse(byte[] p, int len, String source, Map<String, String> instanceService,
		Map<String, Object[]> srv, Map<String, String> hosts) throws Exception {
	int qd = u16(p, 4), an = u16(p, 6), ns = u16(p, 8), ar = u16(p, 10);
	int[] pos = new int[] {12};
	for (int i = 0; i < qd; i++) { mdnsName(p, pos); pos[0] += 4; }
	int records = an + ns + ar;
	for (int i = 0; i < records && pos[0] < len; i++) {
		String name = mdnsName(p, pos);
		int type = u16(p, pos[0]);
		int rdLen = u16(p, pos[0] + 8);
		int rd = pos[0] + 10;
		if (type == 12) {                            // PTR: service -> instance
			int[] q = new int[] {rd};
			String instance = mdnsName(p, q);
			for (String[] s : MDNS_SERVICES) if (name.equalsIgnoreCase(s[0])) instanceService.put(instance, s[1]);
		} else if (type == 33) {                     // SRV: instance -> port, target
			int port = u16(p, rd + 4);
			int[] q = new int[] {rd + 6};
			String target = mdnsName(p, q);
			srv.put(name, new Object[] {port, target, source});
		} else if (type == 1 && rdLen == 4) {        // A: host -> IPv4
			hosts.put(name, (p[rd] & 0xff) + "." + (p[rd + 1] & 0xff) + "." + (p[rd + 2] & 0xff) + "." + (p[rd + 3] & 0xff));
		}
		pos[0] = rd + rdLen;
	}
}

private static int u16(byte[] p, int i) {
	return ((p[i] & 0xff) << 8) | (p[i + 1] & 0xff);
}

// Reads a DNS name (with compression pointers) and advances pos.
private static String mdnsName(byte[] p, int[] pos) throws Exception {
	StringBuilder sb = new StringBuilder();
	int i = pos[0];
	boolean jumped = false;
	for (int guard = 0; guard < 128; guard++) {
		int len = p[i] & 0xff;
		if (len == 0) { i++; break; }
		if ((len & 0xC0) == 0xC0) {
			int ptr = ((len & 0x3F) << 8) | (p[i + 1] & 0xff);
			if (!jumped) pos[0] = i + 2;
			jumped = true;
			i = ptr;
			continue;
		}
		i++;
		if (sb.length() > 0) sb.append('.');
		sb.append(new String(p, i, len, "UTF-8"));
		i += len;
	}
	if (!jumped) pos[0] = i;
	return sb.toString();
}
#End If
