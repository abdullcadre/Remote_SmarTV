B4A=true
Group=Network
ModulesStructureVersion=1
Type=Class
Version=9.85
@EndOfDesignText@
'TvDiscovery - finds devices on the local network that accept ADB connections.
'1. Probes the port (default 5555) on every address of the local /24 subnet.
'2. In parallel sends an SSDP (UPnP/DLNA) search to get each device's friendly name.
'Takes about 3-4 seconds. Works in B4A and B4J.
'
'Usage:
'  discovery.Initialize(Me, "Discovery")
'  discovery.Scan(5555)
'  Sub Discovery_DeviceFound (Ip As String, Name As String)
'  Sub Discovery_ScanCompleted (Count As Int)
'
'Android: the friendly name is read over plain HTTP, so the manifest needs
'SetApplicationAttribute(android:usesCleartextTraffic, "true").
#Event: DeviceFound (Ip As String, Name As String)
#Event: ScanCompleted (Count As Int)

Sub Class_Globals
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

Public Sub Scan (Port As Int)
	If mScanning Then Return
	mScanning = True
	native.RunMethod("discover", Array(Port))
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

Private Sub Disc_Found (Ip As String, Name As String)
	CallSub3(mCallBack, mEventName & "_DeviceFound", Ip, Name)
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

private void discEvent(String name, Object... params) {
	ba.raiseEventFromDifferentThread(this, null, 0, name, false, params);
}

public void discover(final int port) {
	new Thread(new Runnable() { public void run() {
		try {
			final String local = localIp();
			if (local == null) { discEvent("disc_done", 0); return; }
			final String prefix = local.substring(0, local.lastIndexOf('.') + 1);

			final Map<String, String> locations = new ConcurrentHashMap<String, String>();
			Thread ssdp = new Thread(new Runnable() { public void run() { ssdpSearch(locations); }});
			ssdp.start();

			final List<String> found = Collections.synchronizedList(new ArrayList<String>());
			ExecutorService pool = Executors.newFixedThreadPool(64);
			for (int i = 1; i < 255; i++) {
				final String ip = prefix + i;
				if (ip.equals(local)) continue;
				pool.execute(new Runnable() { public void run() {
					Socket s = new Socket();
					try { s.connect(new InetSocketAddress(ip, port), 600); found.add(ip); }
					catch (Exception e) { }
					finally { try { s.close(); } catch (Exception e) { } }
				}});
			}
			pool.shutdown();
			pool.awaitTermination(20, TimeUnit.SECONDS);
			ssdp.join(5000);

			List<String> sorted = new ArrayList<String>(found);
			Collections.sort(sorted, new Comparator<String>() {
				public int compare(String a, String b) { return lastOctet(a) - lastOctet(b); }
			});
			for (String ip : sorted) {
				String loc = locations.get(ip);
				discEvent("disc_found", ip, loc == null ? "" : friendlyName(loc));
			}
			discEvent("disc_done", sorted.size());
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
#End If
