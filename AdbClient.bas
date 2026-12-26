B4A=true
Group=Network
ModulesStructureVersion=1
Type=Class
Version=9.85
@EndOfDesignText@
'AdbClient - minimal ADB (Android Debug Bridge) client over TCP, written in inline Java.
'Connects to an Android device with network debugging enabled (default port 5555),
'authenticates with an RSA key (the device asks the user once to allow it) and:
'  - runs shell commands (keys, text, apps)
'  - returns command output and PNG screenshots
'  - lists folders, downloads and uploads files (ADB "sync" protocol)
'  - installs APKs
'
'No external libraries: only JavaObject. Works in B4A and B4J.
'
'Usage:
'  adb.Initialize(Me, "Tv")
'  adb.Connect("192.168.1.132", adb.DEFAULT_PORT, xui.DefaultFolder)
'  Sub Tv_Connected
'      adb.SendKey(TvKeys.DPAD_RIGHT)
'      adb.ListFolder("/sdcard/", "home")
'  End Sub
'  Sub Tv_FolderListed (Tag As String, Folder As AdbFolder) 'Folder.Entries = List of AdbFileEntry
#Event: Connected
#Event: Error (Message As String)
#Event: Status (Code As String)
#Event: QueryResult (Tag As String, Output As String)
#Event: Screenshot (Png() As Byte)
#Event: FolderListed (Tag As String, Folder As AdbFolder)
#Event: TransferProgress (Transfer As AdbTransfer)
#Event: TransferCompleted (Transfer As AdbTransfer)

Sub Class_Globals
	Type AdbFileEntry (Name As String, Path As String, Size As Long, IsFolder As Boolean, IsLink As Boolean, Modified As Long)
	'Result of ListFolder. Entries: folders first, then files (sorted by name).
	Type AdbFolder (Path As String, Entries As List, Success As Boolean, Message As String)
	'Progress / result of Download, Upload and InstallApk.
	Type AdbTransfer (Tag As String, Done As Long, Total As Long, Finished As Boolean, Success As Boolean, Message As String)

	Public Const DEFAULT_PORT As Int = 5555
	'Error message raised when the device refuses the key.
	Public Const ERROR_AUTH_REFUSED As String = "auth_refused"
	'Status raised while the device shows the "Allow debugging?" dialog.
	Public Const STATUS_AUTH_PROMPT As String = "auth_prompt"
	'Text printed by MakeFolder / DeletePath / RenamePath when they succeed.
	Public Const OK_MARK As String = "__OK__"
	'Temporary location used to install APKs.
	Private Const APK_TEMP As String = "/data/local/tmp/smarttvremote_install.apk"

	Private mCallBack As Object
	Private mEventName As String
	Private native As JavaObject
	Private mConnected As Boolean
	Private mHost As String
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
	mHost = Host
	native.RunMethod("adbConnect", Array(Host, Port, KeyFolder))
End Sub

Public Sub Close
	mConnected = False
	native.RunMethod("adbClose", Null)
End Sub

Public Sub getIsConnected As Boolean
	Return mConnected
End Sub

'Address of the connected (or last) device.
Public Sub getHost As String
	Return mHost
End Sub

'---------- shell ----------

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

'Quotes text for "input text" (spaces become %s).
Public Sub QuoteText (Text As String) As String
	Return "'" & Text.Replace(" ", "%s").Replace("'", "'\''") & "'"
End Sub

'Quotes a path or argument for the shell.
Public Sub QuoteArg (Text As String) As String
	Return "'" & Text.Replace("'", "'\''") & "'"
End Sub

'---------- files ----------

'Lists a folder of the device. Raises FolderListed (check Folder.Success).
'Use a trailing "/" for links such as "/sdcard/".
Public Sub ListFolder (Path As String, Tag As String)
	If mConnected Then native.RunMethod("adbList", Array(Path, Tag))
End Sub

'Downloads RemotePath into Output (an OutputStream, closed at the end).
'TotalSize is only used for the progress (-1 if unknown).
'Raises TransferProgress and TransferCompleted.
Public Sub Download (RemotePath As String, Output As Object, TotalSize As Long, Tag As String)
	If mConnected Then native.RunMethod("adbPull", Array(RemotePath, Output, TotalSize, Tag))
End Sub

'Uploads Input (an InputStream with Size bytes, closed at the end) to RemotePath.
'Raises TransferProgress and TransferCompleted.
Public Sub Upload (Input As Object, Size As Long, RemotePath As String, Tag As String)
	If mConnected Then native.RunMethod("adbPush", Array(Input, Size, RemotePath, Tag, ""))
End Sub

'Uploads an APK and installs it (pm install -r). TransferCompleted.Message has the output.
Public Sub InstallApk (Input As Object, Size As Long, Tag As String)
	Dim cmd As String = "pm install -r " & APK_TEMP & "; rm -f " & APK_TEMP
	If mConnected Then native.RunMethod("adbPush", Array(Input, Size, APK_TEMP, Tag, cmd))
End Sub

'Installs an app made of several APK files (Google Play delivers apps in parts: the main one
'and others for the screen and the language). Paths: full paths of files of this device.
'Raises the same events as InstallApk.
Public Sub InstallApks (Paths() As String, Tag As String)
	If mConnected Then native.RunMethod("adbInstallAll", Array(Paths, Tag))
End Sub

'Creates a folder (and missing parents). Raises QueryResult(Tag, Output);
'Output contains OK_MARK on success, otherwise the error message.
Public Sub MakeFolder (Path As String, Tag As String)
	Query("mkdir -p " & QuoteArg(Path) & " && echo " & OK_MARK, Tag)
End Sub

'Deletes a file or a folder with all its contents. Raises QueryResult (see MakeFolder).
Public Sub DeletePath (Path As String, Tag As String)
	Query("rm -rf " & QuoteArg(Path) & " && echo " & OK_MARK, Tag)
End Sub

'Renames or moves a file / folder. Raises QueryResult (see MakeFolder).
Public Sub RenamePath (FromPath As String, ToPath As String, Tag As String)
	Query("mv " & QuoteArg(FromPath) & " " & QuoteArg(ToPath) & " && echo " & OK_MARK, Tag)
End Sub

'True if Name can be used as a file or folder name.
Public Sub IsValidName (Name As String) As Boolean
	Return Name.Trim.Length > 0 And Name.Contains("/") = False And Name <> "." And Name <> ".."
End Sub

'Joins a folder and a name with a single "/".
Public Sub JoinPath (Folder As String, Name As String) As String
	If Folder.EndsWith("/") Then Return Folder & Name
	Return Folder & "/" & Name
End Sub

'Parent folder of Path ("/" for the root).
Public Sub ParentPath (Path As String) As String
	Dim p As String = Path
	If p.EndsWith("/") And p.Length > 1 Then p = p.SubString2(0, p.Length - 1)
	Dim i As Int = p.LastIndexOf("/")
	If i <= 0 Then Return "/"
	Return p.SubString2(0, i + 1)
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

Private Sub NewFolder (Path As String) As AdbFolder
	Dim f As AdbFolder
	f.Initialize
	f.Path = Path
	f.Entries.Initialize
	Return f
End Sub

'Data: one line per entry, "name<TAB>size<TAB>type<TAB>time" (type 1 = folder, 2 = link).
Private Sub Adb_List (Tag As String, Path As String, Data As String)
	Dim folder As AdbFolder = NewFolder(Path)
	Dim files As List
	files.Initialize
	For Each line As String In Regex.Split("\n", Data)
		Dim f() As String = Regex.Split("\t", line)
		If f.Length < 4 Then Continue
		Dim e As AdbFileEntry
		e.Initialize
		e.Name = f(0)
		e.Path = JoinPath(Path, f(0))
		e.Size = f(1)
		e.IsFolder = (f(2) = "1")
		e.IsLink = (f(2) = "2")
		e.Modified = f(3) * 1000
		If e.IsFolder Or e.IsLink Then folder.Entries.Add(e) Else files.Add(e)
	Next
	folder.Entries.SortTypeCaseInsensitive("Name", True)
	files.SortTypeCaseInsensitive("Name", True)
	folder.Entries.AddAll(files)
	folder.Success = True
	CallSub3(mCallBack, mEventName & "_FolderListed", Tag, folder)
End Sub

Private Sub Adb_ListError (Tag As String, Path As String, Message As String)
	Dim folder As AdbFolder = NewFolder(Path)
	folder.Message = Message
	CallSub3(mCallBack, mEventName & "_FolderListed", Tag, folder)
End Sub

Private Sub NewTransfer (Tag As String, Done As Long, Total As Long) As AdbTransfer
	Dim t As AdbTransfer
	t.Initialize
	t.Tag = Tag
	t.Done = Done
	t.Total = Total
	Return t
End Sub

Private Sub Adb_Progress (Tag As String, Done As Long, Total As Long)
	CallSub2(mCallBack, mEventName & "_TransferProgress", NewTransfer(Tag, Done, Total))
End Sub

Private Sub Adb_Transfer (Tag As String, Success As Boolean, Message As String)
	Dim t As AdbTransfer = NewTransfer(Tag, 0, 0)
	t.Finished = True
	t.Success = Success
	t.Message = Message
	CallSub2(mCallBack, mEventName & "_TransferCompleted", t)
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
import java.util.concurrent.atomic.AtomicInteger;
import javax.crypto.Cipher;

private static final int A_CNXN = 0x4e584e43, A_AUTH = 0x48545541, A_OPEN = 0x4e45504f,
	A_OKAY = 0x59414b4f, A_CLSE = 0x45534c43, A_WRTE = 0x45545257;
private static final int AUTH_TOKEN = 1, AUTH_SIGNATURE = 2, AUTH_RSAPUBLICKEY = 3;
private static final String SCREEN_TAG = "__screenshot__";
private static final byte[] SHA1_PREFIX = {0x30,0x21,0x30,0x09,0x06,0x05,0x2b,0x0e,0x03,0x02,0x1a,0x05,0x00,0x04,0x14};
private static final byte[] EOF = new byte[0];
private static final int SYNC_LIST = syncId("LIST"), SYNC_DENT = syncId("DENT"), SYNC_DONE = syncId("DONE"),
	SYNC_RECV = syncId("RECV"), SYNC_DATA = syncId("DATA"), SYNC_SEND = syncId("SEND"),
	SYNC_OKAY = syncId("OKAY"), SYNC_FAIL = syncId("FAIL"), SYNC_QUIT = syncId("QUIT");
private static final int SYNC_MAX_DATA = 64 * 1024;

private static int syncId(String s) {
	return s.charAt(0) | (s.charAt(1) << 8) | (s.charAt(2) << 16) | (s.charAt(3) << 24);
}

// One logical ADB stream (OPEN ... CLSE).
private final class AdbStream {
	final int localId;
	volatile int remoteId;
	volatile boolean closed;
	final Semaphore ready = new Semaphore(0);              // released on OKAY and on CLSE
	final LinkedBlockingQueue<byte[]> incoming = new LinkedBlockingQueue<byte[]>();
	ByteArrayOutputStream collect;                          // output of queries
	boolean discard;                                        // fire-and-forget shell
	String tag;
	byte[] pending;
	int pendingPos;
	AdbStream(int id) { localId = id; }
}

private volatile Socket adbSock;
private volatile DataInputStream adbIn;
private volatile OutputStream adbOut;
private volatile boolean adbReady;
private volatile int adbGen = 0;
private volatile int adbMaxData = 4096;
private final AtomicInteger adbIds = new AtomicInteger(0);
private final Map<Integer, AdbStream> adbStreams = new ConcurrentHashMap<Integer, AdbStream>();
private final ExecutorService adbWriter = Executors.newSingleThreadExecutor();
private final ExecutorService adbTransfers = Executors.newSingleThreadExecutor();

private void adbEvent(String name, Object... params) {
	ba.raiseEventFromDifferentThread(this, null, 0, name, false, params);
}

// B4X may pass its stream wrappers; use the underlying Java object.
private static Object adbUnwrap(Object o) {
	if (o instanceof anywheresoftware.b4a.AbsObjectWrapper) return ((anywheresoftware.b4a.AbsObjectWrapper) o).getObject();
	return o;
}

private static String adbMessage(Exception e) {
	return e.getMessage() == null ? e.toString() : e.getMessage();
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
				if (h[0] == A_CNXN) {
					adbMaxData = Math.max(4096, Math.min(h[2], 256 * 1024));
					break;
				}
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
				adbFailAllStreams();
				adbEvent("adb_error", adbMessage(e));
			}
		}
	}}).start();
}

public void adbClose() {
	adbGen++;
	adbReady = false;
	adbFailAllStreams();
	final Socket s = adbSock;
	adbSock = null;
	adbOut = null;
	if (s != null) {
		new Thread(new Runnable() { public void run() {
			try { s.close(); } catch (Exception ignore) {}
		}}).start();
	}
}

// Unblocks transfers waiting on streams of a closed connection.
private void adbFailAllStreams() {
	for (AdbStream st : adbStreams.values()) {
		st.closed = true;
		st.incoming.offer(EOF);
		st.ready.release();
	}
	adbStreams.clear();
}

// Dispatches device messages to their streams.
private void adbReaderLoop() throws IOException {
	while (true) {
		int[] h = new int[4];
		byte[] data = adbRead(h);
		int arg0 = h[1], arg1 = h[2];
		AdbStream st = adbStreams.get(arg1);
		if (h[0] == A_OKAY) {
			if (st != null) { st.remoteId = arg0; st.ready.release(); }
		} else if (h[0] == A_WRTE) {
			if (st != null) {
				if (st.collect != null) st.collect.write(data, 0, data.length);
				else if (!st.discard) st.incoming.offer(data);
			}
			adbPost(A_OKAY, arg1, arg0);
		} else if (h[0] == A_CLSE) {
			if (st != null) {
				adbStreams.remove(arg1);
				st.closed = true;
				st.incoming.offer(EOF);
				st.ready.release();
				if (st.collect != null && st.tag != null) {
					if (SCREEN_TAG.equals(st.tag)) adbEvent("adb_screen", (Object) st.collect.toByteArray());
					else adbEvent("adb_result", st.tag, new String(st.collect.toByteArray(), "UTF-8"));
				}
				adbPost(A_CLSE, arg1, arg0);
			}
		}
	}
}

private void adbPost(final int cmd, final int arg0, final int arg1) {
	adbWriter.execute(new Runnable() { public void run() {
		try { adbSend(cmd, arg0, arg1, new byte[0]); } catch (Exception ignore) {}
	}});
}

// ---------- streams ----------

private AdbStream adbNewStream(String tag, boolean collect, boolean discard) {
	AdbStream st = new AdbStream(adbIds.incrementAndGet());
	st.tag = tag;
	st.discard = discard;
	if (collect) st.collect = new ByteArrayOutputStream(64 * 1024);
	adbStreams.put(st.localId, st);
	return st;
}

// Opens a stream without waiting (output collected or discarded).
private void adbOpenAsync(final String service, final String tag, final boolean collect) {
	if (!adbReady) return;
	adbWriter.execute(new Runnable() { public void run() {
		try {
			AdbStream st = adbNewStream(tag, collect, !collect);
			adbSend(A_OPEN, st.localId, 0, (service + "\0").getBytes("UTF-8"));
		} catch (Exception e) {
			adbEvent("adb_error", e.toString());
		}
	}});
}

public void adbShell(String cmd) { adbOpenAsync("shell:" + cmd, null, false); }
public void adbQuery(String cmd, String tag) { adbOpenAsync("shell:" + cmd, tag, true); }
public void adbCapture() { adbOpenAsync("exec:screencap -p", SCREEN_TAG, true); }

// Opens a stream and waits until the device accepts it (used by transfers).
private AdbStream adbOpenBlocking(String service) throws Exception {
	if (!adbReady) throw new IOException("not connected");
	AdbStream st = adbNewStream(null, false, false);
	adbSend(A_OPEN, st.localId, 0, (service + "\0").getBytes("UTF-8"));
	if (!st.ready.tryAcquire(10, TimeUnit.SECONDS) || st.closed) {
		adbStreams.remove(st.localId);
		throw new IOException("could not open " + service);
	}
	return st;
}

private void adbCloseStream(AdbStream st) {
	if (st == null || st.closed) return;
	st.closed = true;
	adbStreams.remove(st.localId);
	try { adbSend(A_CLSE, st.localId, st.remoteId, new byte[0]); } catch (Exception ignore) {}
}

// Writes data in chunks, waiting for the device OKAY after each one (flow control).
private void adbStreamWrite(AdbStream st, byte[] data, int off, int len) throws Exception {
	while (len > 0) {
		int n = Math.min(len, adbMaxData);
		byte[] chunk = new byte[n];
		System.arraycopy(data, off, chunk, 0, n);
		adbSend(A_WRTE, st.localId, st.remoteId, chunk);
		if (!st.ready.tryAcquire(20, TimeUnit.SECONDS)) throw new IOException("timeout");
		if (st.closed) throw new IOException("connection closed");
		off += n;
		len -= n;
	}
}

private void adbStreamRead(AdbStream st, byte[] buf, int off, int len) throws Exception {
	while (len > 0) {
		if (st.pending == null || st.pendingPos >= st.pending.length) {
			byte[] next = st.incoming.poll(20, TimeUnit.SECONDS);
			if (next == null) throw new IOException("timeout");
			if (next == EOF) throw new EOFException("connection closed");
			st.pending = next;
			st.pendingPos = 0;
		}
		int n = Math.min(len, st.pending.length - st.pendingPos);
		System.arraycopy(st.pending, st.pendingPos, buf, off, n);
		st.pendingPos += n;
		off += n;
		len -= n;
	}
}

private int adbStreamReadInt(AdbStream st) throws Exception {
	byte[] b = new byte[4];
	adbStreamRead(st, b, 0, 4);
	return ByteBuffer.wrap(b).order(ByteOrder.LITTLE_ENDIAN).getInt();
}

// Reads all output until the device closes the stream.
private String adbStreamReadAll(AdbStream st, int timeoutSeconds) throws Exception {
	ByteArrayOutputStream bo = new ByteArrayOutputStream();
	while (true) {
		byte[] next = st.incoming.poll(timeoutSeconds, TimeUnit.SECONDS);
		if (next == null || next == EOF) break;
		bo.write(next, 0, next.length);
	}
	return new String(bo.toByteArray(), "UTF-8");
}

// ---------- sync protocol (files) ----------

private void syncRequest(AdbStream st, int id, String arg) throws Exception {
	byte[] a = arg.getBytes("UTF-8");
	ByteBuffer bb = ByteBuffer.allocate(8 + a.length).order(ByteOrder.LITTLE_ENDIAN);
	bb.putInt(id).putInt(a.length).put(a);
	adbStreamWrite(st, bb.array(), 0, bb.capacity());
}

private void syncQuit(AdbStream st) {
	try {
		ByteBuffer bb = ByteBuffer.allocate(8).order(ByteOrder.LITTLE_ENDIAN);
		bb.putInt(SYNC_QUIT).putInt(0);
		adbStreamWrite(st, bb.array(), 0, 8);
	} catch (Exception ignore) {}
}

private String syncReadFail(AdbStream st, int len) throws Exception {
	byte[] m = new byte[len];
	adbStreamRead(st, m, 0, len);
	return new String(m, "UTF-8");
}

public void adbList(final String path, final String tag) {
	adbTransfers.execute(new Runnable() { public void run() {
		AdbStream st = null;
		try {
			st = adbOpenBlocking("sync:");
			syncRequest(st, SYNC_LIST, path);
			StringBuilder sb = new StringBuilder();
			byte[] head = new byte[20];
			while (true) {
				adbStreamRead(st, head, 0, 20);
				ByteBuffer bb = ByteBuffer.wrap(head).order(ByteOrder.LITTLE_ENDIAN);
				int id = bb.getInt(), mode = bb.getInt(), size = bb.getInt(), time = bb.getInt(), nameLen = bb.getInt();
				if (id == SYNC_DONE) break;
				if (id == SYNC_FAIL) throw new IOException(syncReadFail(st, nameLen));
				if (id != SYNC_DENT) throw new IOException("unexpected sync response");
				byte[] nb = new byte[nameLen];
				adbStreamRead(st, nb, 0, nameLen);
				String name = new String(nb, "UTF-8");
				if (name.equals(".") || name.equals("..")) continue;
				int type = mode & 0170000;
				int kind = type == 0040000 ? 1 : (type == 0120000 ? 2 : 0);
				sb.append(name).append('\t').append(size & 0xffffffffL).append('\t')
					.append(kind).append('\t').append(time & 0xffffffffL).append('\n');
			}
			syncQuit(st);
			adbEvent("adb_list", tag, path, sb.toString());
		} catch (Exception e) {
			adbEvent("adb_listerror", tag, path, adbMessage(e));
		} finally {
			adbCloseStream(st);
		}
	}});
}

public void adbPull(final String remote, final Object outObj, final long total, final String tag) {
	adbTransfers.execute(new Runnable() { public void run() {
		OutputStream out = (OutputStream) adbUnwrap(outObj);
		AdbStream st = null;
		long done = 0, lastEvent = 0;
		try {
			st = adbOpenBlocking("sync:");
			syncRequest(st, SYNC_RECV, remote);
			byte[] buf = new byte[SYNC_MAX_DATA];
			while (true) {
				int id = adbStreamReadInt(st);
				int len = adbStreamReadInt(st);
				if (id == SYNC_DONE) break;
				if (id == SYNC_FAIL) throw new IOException(syncReadFail(st, len));
				if (id != SYNC_DATA) throw new IOException("unexpected sync response");
				while (len > 0) {
					int n = Math.min(len, buf.length);
					adbStreamRead(st, buf, 0, n);
					out.write(buf, 0, n);
					len -= n;
					done += n;
				}
				long now = System.currentTimeMillis();
				if (now - lastEvent > 200) { lastEvent = now; adbEvent("adb_progress", tag, done, total); }
			}
			out.flush();
			syncQuit(st);
			adbEvent("adb_progress", tag, done, total);
			adbEvent("adb_transfer", tag, true, "");
		} catch (Exception e) {
			adbEvent("adb_transfer", tag, false, adbMessage(e));
		} finally {
			try { out.close(); } catch (Exception ignore) {}
			adbCloseStream(st);
		}
	}});
}

// Uploads a file; when afterCommand is not empty it runs it and reports its output.
public void adbPush(final Object inObj, final long total, final String remote, final String tag, final String afterCommand) {
	adbTransfers.execute(new Runnable() { public void run() {
		InputStream in = (InputStream) adbUnwrap(inObj);
		AdbStream st = null;
		long done = 0, lastEvent = 0;
		try {
			st = adbOpenBlocking("sync:");
			syncRequest(st, SYNC_SEND, remote + ",33188"); // 0100644
			byte[] packet = new byte[8 + SYNC_MAX_DATA];
			ByteBuffer header = ByteBuffer.wrap(packet).order(ByteOrder.LITTLE_ENDIAN);
			int n;
			while ((n = in.read(packet, 8, SYNC_MAX_DATA)) > 0) {
				header.putInt(0, SYNC_DATA);
				header.putInt(4, n);
				adbStreamWrite(st, packet, 0, 8 + n);
				done += n;
				long now = System.currentTimeMillis();
				if (now - lastEvent > 200) { lastEvent = now; adbEvent("adb_progress", tag, done, total); }
			}
			ByteBuffer fin = ByteBuffer.allocate(8).order(ByteOrder.LITTLE_ENDIAN);
			fin.putInt(SYNC_DONE).putInt((int) (System.currentTimeMillis() / 1000));
			adbStreamWrite(st, fin.array(), 0, 8);
			int id = adbStreamReadInt(st);
			int len = adbStreamReadInt(st);
			if (id == SYNC_FAIL) throw new IOException(syncReadFail(st, len));
			if (id != SYNC_OKAY) throw new IOException("unexpected sync response");
			syncQuit(st);
			adbCloseStream(st);
			st = null;
			adbEvent("adb_progress", tag, done, total);
			if (afterCommand == null || afterCommand.length() == 0) {
				adbEvent("adb_transfer", tag, true, "");
			} else {
				AdbStream sh = adbOpenBlocking("shell:" + afterCommand);
				String output = adbStreamReadAll(sh, 180).trim();
				adbCloseStream(sh);
				adbEvent("adb_transfer", tag, output.contains("Success"), output);
			}
		} catch (Exception e) {
			adbEvent("adb_transfer", tag, false, adbMessage(e));
		} finally {
			try { in.close(); } catch (Exception ignore) {}
			adbCloseStream(st);
		}
	}});
}

// Uploads the APK files one by one and installs them together, in one "pm" session.
public void adbInstallAll(final String[] paths, final String tag) {
	adbTransfers.execute(new Runnable() { public void run() {
		final String temp = "/data/local/tmp/smarttvremote_part";
		try {
			long total = 0, done = 0;
			for (String p : paths) total += new File(p).length();
			// Without the size and "-" (standard input), some Android versions refuse to read the file
			StringBuilder cmd = new StringBuilder("S=$(pm install-create -r); S=${S##*\\[}; S=${S%%\\]*}; ");
			for (int i = 0; i < paths.length; i++) {
				File f = new File(paths[i]);
				String remote = temp + i + ".apk";
				done = adbSendFile(f, remote, tag, done, total);
				cmd.append("cat ").append(remote).append(" | pm install-write -S ").append(f.length())
					.append(" $S part").append(i).append(".apk - >/dev/null 2>&1; ");
			}
			cmd.append("pm install-commit $S 2>&1; rm -f ").append(temp).append("*.apk");
			AdbStream sh = adbOpenBlocking("shell:" + cmd);
			String output = adbStreamReadAll(sh, 180).trim();
			adbCloseStream(sh);
			adbEvent("adb_transfer", tag, output.contains("Success"), output);
		} catch (Exception e) {
			adbEvent("adb_transfer", tag, false, adbMessage(e));
		}
	}});
}

// Sends one file with the sync protocol. Returns the bytes sent so far, for the progress.
private long adbSendFile(File file, String remote, String tag, long done, long total) throws Exception {
	InputStream in = new FileInputStream(file);
	AdbStream st = null;
	long lastEvent = 0;
	try {
		st = adbOpenBlocking("sync:");
		syncRequest(st, SYNC_SEND, remote + ",33188"); // 0100644
		byte[] packet = new byte[8 + SYNC_MAX_DATA];
		ByteBuffer header = ByteBuffer.wrap(packet).order(ByteOrder.LITTLE_ENDIAN);
		int n;
		while ((n = in.read(packet, 8, SYNC_MAX_DATA)) > 0) {
			header.putInt(0, SYNC_DATA);
			header.putInt(4, n);
			adbStreamWrite(st, packet, 0, 8 + n);
			done += n;
			long now = System.currentTimeMillis();
			if (now - lastEvent > 200) { lastEvent = now; adbEvent("adb_progress", tag, done, total); }
		}
		ByteBuffer fin = ByteBuffer.allocate(8).order(ByteOrder.LITTLE_ENDIAN);
		fin.putInt(SYNC_DONE).putInt((int) (System.currentTimeMillis() / 1000));
		adbStreamWrite(st, fin.array(), 0, 8);
		int id = adbStreamReadInt(st);
		int len = adbStreamReadInt(st);
		if (id == SYNC_FAIL) throw new IOException(syncReadFail(st, len));
		if (id != SYNC_OKAY) throw new IOException("unexpected sync response");
		syncQuit(st);
		return done;
	} finally {
		try { in.close(); } catch (Exception ignore) {}
		adbCloseStream(st);
	}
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
