B4A=true
Group=Network
ModulesStructureVersion=1
Type=Class
Version=9.85
@EndOfDesignText@
'AdbClient - minimal ADB (Android Debug Bridge) client over TCP, written in inline Java.
'Connects to an Android device with network debugging enabled (default port 5555),
'authenticates with an RSA key (the device asks the user once to allow it) and runs
'shell commands such as "input keyevent 22".
'
'No external libraries: only JavaObject. Works in B4A and B4J.
'
'Usage:
'  adb.Initialize(Me, "Tv")
'  adb.Connect("192.168.1.132", adb.DEFAULT_PORT, xui.DefaultFolder)
'  Sub Tv_Connected
'      adb.SendKey(KeyCodes.DPAD_RIGHT)
'  End Sub
#Event: Connected
#Event: Error (Message As String)
#Event: Status (Code As String)
#Event: QueryResult (Tag As String, Output As String)
#Event: Screenshot (Png() As Byte)

Sub Class_Globals
	Public Const DEFAULT_PORT As Int = 5555
	'Error message raised when the device refuses the key.
	Public Const ERROR_AUTH_REFUSED As String = "auth_refused"
	'Status raised while the device shows the "Allow debugging?" dialog.
	Public Const STATUS_AUTH_PROMPT As String = "auth_prompt"

	Private mCallBack As Object
	Private mEventName As String
	Private native As JavaObject
	Private mConnected As Boolean
End Sub

Public Sub Initialize (Callback As Object, EventName As String)
	mCallBack = Callback
	mEventName = EventName
	native = Me
End Sub

'Connects to Host:Port. KeyFolder is where the RSA key pair is stored
'(keep it so the device remembers the authorization).
Public Sub Connect (Host As String, Port As Int, KeyFolder As String)
	mConnected = False
	native.RunMethod("adbConnect", Array(Host, Port, KeyFolder))
End Sub

Public Sub Close
	mConnected = False
	native.RunMethod("adbClose", Null)
End Sub

Public Sub getIsConnected As Boolean
	Return mConnected
End Sub

'Runs a shell command without reading its output.
Public Sub Shell (Command As String)
	If mConnected Then native.RunMethod("adbShell", Array(Command))
End Sub

Public Sub SendKey (KeyCode As Int)
	Shell("input keyevent " & KeyCode)
End Sub

'Runs a shell command and raises QueryResult(Tag, Output) when it finishes.
Public Sub Query (Command As String, Tag As String)
	If mConnected Then native.RunMethod("adbQuery", Array(Command, Tag))
End Sub

'Takes a PNG screenshot of the device. Raises Screenshot(Png).
Public Sub CaptureScreen
	If mConnected Then native.RunMethod("adbCapture", Null)
End Sub

'Opens an app by package name (tries the TV launcher first, then the normal one).
Public Sub LaunchApp (PackageName As String)
	Shell("monkey -p " & PackageName & " -c android.intent.category.LEANBACK_LAUNCHER 1 || monkey -p " & PackageName & " 1")
End Sub

'Types text on the device. Spaces become %s and the text is quoted for the shell.
Public Sub TypeText (Text As String)
	If Text.Length = 0 Then Return
	Shell("input text " & QuoteText(Text))
End Sub

Public Sub QuoteText (Text As String) As String
	Return "'" & Text.Replace(" ", "%s").Replace("'", "'\''") & "'"
End Sub

'---------- events coming from the Java code (already on the main thread) ----------

Private Sub Adb_Connected
	mConnected = True
	CallSub(mCallBack, mEventName & "_Connected")
End Sub

Private Sub Adb_Error (Message As String)
	mConnected = False
	CallSub2(mCallBack, mEventName & "_Error", Message)
End Sub

Private Sub Adb_Status (Code As String)
	CallSub2(mCallBack, mEventName & "_Status", Code)
End Sub

Private Sub Adb_Result (Tag As String, Output As String)
	CallSub3(mCallBack, mEventName & "_QueryResult", Tag, Output)
End Sub

Private Sub Adb_Screen (Png() As Byte)
	CallSub2(mCallBack, mEventName & "_Screenshot", Png)
End Sub

#If JAVA
import java.io.*;
import java.net.*;
import java.math.BigInteger;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.security.*;
import java.security.interfaces.RSAPublicKey;
import java.security.spec.*;
import java.util.Map;
import java.util.concurrent.*;
import javax.crypto.Cipher;

private static final int A_CNXN = 0x4e584e43, A_AUTH = 0x48545541, A_OPEN = 0x4e45504f,
	A_OKAY = 0x59414b4f, A_CLSE = 0x45534c43, A_WRTE = 0x45545257;
private static final int AUTH_TOKEN = 1, AUTH_SIGNATURE = 2, AUTH_RSAPUBLICKEY = 3;
private static final String SCREEN_TAG = "__screenshot__";
private static final byte[] SHA1_PREFIX = {0x30,0x21,0x30,0x09,0x06,0x05,0x2b,0x0e,0x03,0x02,0x1a,0x05,0x00,0x04,0x14};

private volatile Socket adbSock;
private volatile DataInputStream adbIn;
private volatile OutputStream adbOut;
private volatile boolean adbReady;
private volatile int adbGen = 0;
private int adbNextId = 1;
private final ExecutorService adbWriter = Executors.newSingleThreadExecutor();
private final Map<Integer, ByteArrayOutputStream> adbBuffers = new ConcurrentHashMap<Integer, ByteArrayOutputStream>();
private final Map<Integer, String> adbTags = new ConcurrentHashMap<Integer, String>();

private void adbEvent(String name, Object... params) {
	ba.raiseEventFromDifferentThread(this, null, 0, name, false, params);
}

// ---------- connection ----------

public void adbConnect(final String host, final int port, final String keyDir) {
	adbClose();
	final int myGen = adbGen;
	new Thread(new Runnable() { public void run() {
		Socket s = null;
		try {
			KeyPair kp = adbLoadOrCreateKeys(keyDir);
			s = new Socket();
			s.connect(new InetSocketAddress(host, port), 5000);
			s.setTcpNoDelay(true);
			if (myGen != adbGen) { s.close(); return; }
			adbSock = s;
			adbIn = new DataInputStream(new BufferedInputStream(s.getInputStream()));
			adbOut = s.getOutputStream();

			adbSend(A_CNXN, 0x01000000, 256 * 1024, "host::\0".getBytes("UTF-8"));
			boolean signatureSent = false, keySent = false;
			while (true) {
				int[] h = new int[4];
				byte[] data = adbRead(h);
				if (h[0] == A_CNXN) break;
				if (h[0] == A_AUTH && h[1] == AUTH_TOKEN) {
					if (!signatureSent) {
						signatureSent = true;
						adbSend(A_AUTH, AUTH_SIGNATURE, 0, adbSign(kp.getPrivate(), data));
					} else if (!keySent) {
						keySent = true;
						adbSend(A_AUTH, AUTH_RSAPUBLICKEY, 0, adbPublicKey((RSAPublicKey) kp.getPublic()));
						adbEvent("adb_status", "auth_prompt");
					} else {
						throw new IOException("auth_refused");
					}
				}
			}
			adbReady = true;
			adbEvent("adb_connected");
			adbReaderLoop();
		} catch (Exception e) {
			if (s != null) { try { s.close(); } catch (Exception ignore) {} }
			if (myGen == adbGen) {
				adbReady = false;
				adbSock = null;
				adbEvent("adb_error", e.getMessage() == null ? e.toString() : e.getMessage());
			}
		}
	}}).start();
}

public void adbClose() {
	adbGen++;
	adbReady = false;
	adbBuffers.clear();
	adbTags.clear();
	final Socket s = adbSock;
	adbSock = null;
	adbOut = null;
	if (s != null) {
		new Thread(new Runnable() { public void run() {
			try { s.close(); } catch (Exception ignore) {}
		}}).start();
	}
}

// Reads device messages: acknowledges data and collects the output of queries.
private void adbReaderLoop() throws IOException {
	while (true) {
		int[] h = new int[4];
		byte[] data = adbRead(h);
		final int remoteId = h[1], localId = h[2];
		if (h[0] == A_WRTE) {
			ByteArrayOutputStream bo = adbBuffers.get(localId);
			if (bo != null) bo.write(data, 0, data.length);
			adbPost(A_OKAY, localId, remoteId);
		} else if (h[0] == A_CLSE) {
			ByteArrayOutputStream bo = adbBuffers.remove(localId);
			String tag = adbTags.remove(localId);
			if (bo != null) {
				if (SCREEN_TAG.equals(tag)) adbEvent("adb_screen", (Object) bo.toByteArray());
				else adbEvent("adb_result", tag, new String(bo.toByteArray(), "UTF-8"));
			}
			adbPost(A_CLSE, localId, remoteId);
		}
	}
}

private void adbPost(final int cmd, final int arg0, final int arg1) {
	adbWriter.execute(new Runnable() { public void run() {
		try { adbSend(cmd, arg0, arg1, new byte[0]); } catch (Exception ignore) {}
	}});
}

// ---------- streams ----------

public void adbShell(String cmd) {
	adbOpen("shell:" + cmd, null);
}

public void adbQuery(String cmd, String tag) {
	adbOpen("shell:" + cmd, tag);
}

public void adbCapture() {
	adbOpen("exec:screencap -p", SCREEN_TAG);
}

// Opens a stream for a service; when tag is not null its output is collected.
private void adbOpen(final String service, final String tag) {
	if (!adbReady) return;
	adbWriter.execute(new Runnable() { public void run() {
		try {
			int id = adbNextId++;
			if (tag != null) {
				adbBuffers.put(id, new ByteArrayOutputStream(64 * 1024));
				adbTags.put(id, tag);
			}
			adbSend(A_OPEN, id, 0, (service + "\0").getBytes("UTF-8"));
		} catch (Exception e) {
			adbEvent("adb_error", e.toString());
		}
	}});
}

// ---------- protocol ----------

private synchronized void adbSend(int cmd, int arg0, int arg1, byte[] data) throws IOException {
	int sum = 0;
	for (byte b : data) sum += (b & 0xff);
	ByteBuffer bb = ByteBuffer.allocate(24 + data.length).order(ByteOrder.LITTLE_ENDIAN);
	bb.putInt(cmd).putInt(arg0).putInt(arg1).putInt(data.length).putInt(sum).putInt(cmd ^ 0xffffffff);
	bb.put(data);
	OutputStream out = adbOut;
	if (out == null) throw new IOException("not connected");
	out.write(bb.array());
	out.flush();
}

// h receives: command, arg0, arg1, length
private byte[] adbRead(int[] h) throws IOException {
	byte[] head = new byte[24];
	adbIn.readFully(head);
	ByteBuffer bb = ByteBuffer.wrap(head).order(ByteOrder.LITTLE_ENDIAN);
	h[0] = bb.getInt(); h[1] = bb.getInt(); h[2] = bb.getInt(); h[3] = bb.getInt();
	byte[] data = new byte[h[3]];
	adbIn.readFully(data);
	return data;
}

// ---------- RSA authentication ----------

private byte[] adbSign(PrivateKey key, byte[] token) throws Exception {
	byte[] msg = new byte[SHA1_PREFIX.length + token.length];
	System.arraycopy(SHA1_PREFIX, 0, msg, 0, SHA1_PREFIX.length);
	System.arraycopy(token, 0, msg, SHA1_PREFIX.length, token.length);
	Cipher c = Cipher.getInstance("RSA/ECB/PKCS1Padding");
	c.init(Cipher.ENCRYPT_MODE, key);
	return c.doFinal(msg);
}

// Public key in Android's format (mincrypt RSAPublicKey struct), Base64 + name.
private byte[] adbPublicKey(RSAPublicKey pub) throws Exception {
	BigInteger r32 = BigInteger.ZERO.setBit(32);
	BigInteger n = pub.getModulus();
	BigInteger rr = BigInteger.ZERO.setBit(2048).modPow(BigInteger.valueOf(2), n);
	BigInteger n0inv = r32.subtract(n.remainder(r32).modInverse(r32));
	ByteBuffer bb = ByteBuffer.allocate(524).order(ByteOrder.LITTLE_ENDIAN);
	bb.putInt(64);
	bb.putInt(n0inv.intValue());
	BigInteger t = n;
	for (int i = 0; i < 64; i++) { bb.putInt(t.remainder(r32).intValue()); t = t.shiftRight(32); }
	t = rr;
	for (int i = 0; i < 64; i++) { bb.putInt(t.remainder(r32).intValue()); t = t.shiftRight(32); }
	bb.putInt(pub.getPublicExponent().intValue());
	return (adbBase64(bb.array()) + " b4x@smarttvremote\0").getBytes("UTF-8");
}

private KeyPair adbLoadOrCreateKeys(String dir) throws Exception {
	File fPriv = new File(dir, "adbkey.priv"), fPub = new File(dir, "adbkey.pub");
	KeyFactory kf = KeyFactory.getInstance("RSA");
	if (fPriv.exists() && fPub.exists()) {
		PrivateKey priv = kf.generatePrivate(new PKCS8EncodedKeySpec(adbReadFile(fPriv)));
		PublicKey pub = kf.generatePublic(new X509EncodedKeySpec(adbReadFile(fPub)));
		return new KeyPair(pub, priv);
	}
	KeyPairGenerator g = KeyPairGenerator.getInstance("RSA");
	g.initialize(2048);
	KeyPair kp = g.generateKeyPair();
	adbWriteFile(fPriv, kp.getPrivate().getEncoded());
	adbWriteFile(fPub, kp.getPublic().getEncoded());
	return kp;
}

private static byte[] adbReadFile(File f) throws IOException {
	DataInputStream in = new DataInputStream(new FileInputStream(f));
	try { byte[] b = new byte[(int) f.length()]; in.readFully(b); return b; } finally { in.close(); }
}

private static void adbWriteFile(File f, byte[] b) throws IOException {
	FileOutputStream out = new FileOutputStream(f);
	try { out.write(b); } finally { out.close(); }
}

private static String adbBase64(byte[] d) {
	final String T = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
	StringBuilder sb = new StringBuilder();
	for (int i = 0; i < d.length; i += 3) {
		int b = (d[i] & 0xff) << 16;
		if (i + 1 < d.length) b |= (d[i + 1] & 0xff) << 8;
		if (i + 2 < d.length) b |= (d[i + 2] & 0xff);
		sb.append(T.charAt((b >> 18) & 63)).append(T.charAt((b >> 12) & 63));
		sb.append(i + 1 < d.length ? T.charAt((b >> 6) & 63) : '=');
		sb.append(i + 2 < d.length ? T.charAt(b & 63) : '=');
	}
	return sb.toString();
}
#End If
