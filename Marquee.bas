B4A=true
Group=UI
ModulesStructureVersion=1
Type=Activity
Version=14.2
@EndOfDesignText@
#Region  Activity Attributes
	#FullScreen: True
	#IncludeTitle: False
#End Region

'Marquee - full screen scrolling text, shown ON THE TV.
'It is part of this app: the phone (or the desktop) installs the APK on the TV and controls
'this screen with "am start" commands built by MarqueeCommand. The text moves one
'step per screen frame (Choreographer), so it also works on TVs with animations turned off.
'Back on the TV remote closes it.

Sub Process_Globals
	'Changes with every Marquee fix: the TV log shows which build is installed there
	Private Const BUILD As String = "frames-2"
End Sub

Sub Globals
	Private xui As XUI
	Private native As JavaObject
	Private lblText As Label
	Private lblHint As B4XView
	Private lastSeq As String
	Private currentText As String
	Private currentSize As Float
	Private currentFont As Int = -1
	Private isStopped As Boolean = True
End Sub

Sub Activity_Create (FirstTime As Boolean)
	Log("[Marquee] Activity_Create, FirstTime=" & FirstTime & " build=" & BUILD)
	native.InitializeContext
	native.RunMethod("keepScreenOn", Null)
	Activity.Color = xui.Color_Black

	Dim hint As Label
	hint.Initialize("")
	lblHint = hint
	lblHint.Text = Lang.Get("marquee_waiting")
	lblHint.TextColor = Theme.MUTED
	lblHint.TextSize = 22
	lblHint.SetTextAlignment("CENTER", "CENTER")
	Activity.AddView(lblHint, 0, 0, 100%x, 100%y)

	lblText.Initialize("")
	lblText.SingleLine = True
	lblText.Gravity = Gravity.CENTER_VERTICAL
	lblText.Typeface = Typeface.DEFAULT_BOLD
	lblText.Visible = False
	Activity.AddView(lblText, 0, 0, 100%x, 100%y)
End Sub

Sub Activity_Resume
	Log("[Marquee] Activity_Resume build=" & BUILD)
	Try
		HandleIntent(Activity.GetStartingIntent)
	Catch
		Log("[Marquee] ERROR: " & LastException)
	End Try
End Sub

Sub Activity_Pause (UserClosed As Boolean)
	Log("[Marquee] Activity_Pause, UserClosed=" & UserClosed)
	If UserClosed Then native.RunMethod("stopScroll", Null)
End Sub

Private Sub HandleIntent (Command As Intent)
	If Command.IsInitialized = False Then
		Log("[Marquee] no starting intent")
		Return
	End If
	If Command.HasExtra("cmd") = False Then
		Log("[Marquee] intent without cmd (opened from the launcher)")
		Return
	End If
	Dim seq As String = Extra(Command, "seq", "")
	If seq = lastSeq Then
		Log("[Marquee] seq " & seq & " already applied")
		Return 'already applied (e.g. the screen was resumed)
	End If
	lastSeq = seq
	Log("[Marquee] cmd=" & Extra(Command, "cmd", "") & " seq=" & seq & " text=" & Extra(Command, "text", ""))
	Select Extra(Command, "cmd", "")
		Case "play"
			SafeApply(Command, True)
		Case "update"
			SafeApply(Command, False)
		Case "pause"
			native.RunMethod("pauseScroll", Null)
		Case "stop"
			native.RunMethod("stopScroll", Null)
			isStopped = True
		Case "close"
			native.RunMethod("stopScroll", Null)
			Activity.Finish
	End Select
End Sub

Private Sub Extra (Command As Intent, Name As String, Fallback As String) As String
	If Command.HasExtra(Name) = False Then Return Fallback
	Dim value As Object = Command.GetExtra(Name)
	If value = Null Then Return Fallback
	Return value
End Sub

Private Sub SafeApply (Command As Intent, Play As Boolean)
	Try
		Apply(Command, Play)
		Log("[Marquee] apply finished")
	Catch
		Log("[Marquee] ERROR in apply: " & LastException)
	End Try
End Sub

'Applies the settings. Play = start (or continue); update = only change the look / speed.
Private Sub Apply (Command As Intent, Play As Boolean)
	Dim text As String = Extra(Command, "text", "").Replace(CRLF, "   ")
	If text.Trim = "" Then Return
	Dim speed As Int = Max(1, Min(10, Extra(Command, "speed", "4")))
	Dim sizePercent As Int = Max(10, Min(60, Extra(Command, "size", "30")))
	Dim fg As Int = MarqueeCommand.ParseColor(Extra(Command, "fg", "#FFFFFF"), xui.Color_White)
	Dim bg As Int = MarqueeCommand.ParseColor(Extra(Command, "bg", "#000000"), xui.Color_Black)
	Dim rightToLeft As Boolean = Extra(Command, "dir", "rtl") <> "ltr"
	Dim repeat As Boolean = Extra(Command, "repeat", "1") <> "0"
	Dim fontIndex As Int = MarqueeCommand.CheckFont(Extra(Command, "font", MarqueeCommand.DEFAULT_FONT))
	Log("[Marquee] apply play=" & Play & " speed=" & speed & " size=" & sizePercent & " rtl=" & rightToLeft & " repeat=" & repeat & " font=" & fontIndex)

	Log("[Marquee] step 1: colours")
	Activity.Color = bg
	lblHint.Visible = False
	lblText.TextColor = fg
	If fontIndex <> currentFont Then
		Dim mqFont As B4XFont = MarqueeCommand.LoadFont(fontIndex, 20)
		lblText.Typeface = mqFont.ToNativeFont
	End If
	Log("[Marquee] step 2: font ready")
	Dim px As Float = 100%y * sizePercent / 100
	native.RunMethod("setPixelSize", Array(lblText, px))
	Dim textWidth As Float = native.RunMethod("measure", Array(lblText, text))
	Log("[Marquee] step 3: measured " & textWidth)
	Dim w As Int = textWidth + 40dip
	Dim layoutChanged As Boolean = text <> currentText Or px <> currentSize Or fontIndex <> currentFont
	lblText.Text = text
	lblText.SetLayout(0, 0, w, 100%y)
	lblText.Visible = True
	Log("[Marquee] step 4: label " & lblText.Left & "," & lblText.Top & " " & lblText.Width & "x" & lblText.Height)
	currentText = text
	currentSize = px
	currentFont = fontIndex

	Dim fromX, toX As Float
	If rightToLeft Then
		fromX = 100%x
		toX = -w
	Else
		fromX = -w
		toX = 100%x
	End If
	'speed 1 = 60 dip per second ... speed 10 = 600 dip per second
	Dim pxPerSecond As Float = speed * 60dip
	native.RunMethod("configure", Array(lblText, fromX, toX, pxPerSecond, repeat))
	Log("[Marquee] screen=" & 100%x & "x" & 100%y & " textWidth=" & textWidth & " px=" & px & " from=" & fromX & " to=" & toX)

	Dim paused As Boolean = native.RunMethod("isPaused", Null)
	Dim running As Boolean = native.RunMethod("isRunning", Null)
	Log("[Marquee] step 5: running=" & running & " paused=" & paused & " stopped=" & isStopped & " changed=" & layoutChanged)
	If layoutChanged Or isStopped Or running = False Then
		'new text, new size or stopped: start from the edge of the screen
		If Play Or (running And paused = False) Then
			native.RunMethod("playFrom", Array(fromX))
			isStopped = False
		Else
			native.RunMethod("stopScroll", Null) 'ready at the edge, waiting for Play
		End If
	Else If Play Or paused = False Then
		'same text: continue from where it is, with the new speed / direction
		Dim x As Float = native.RunMethod("currentX", Null)
		native.RunMethod("playFrom", Array(x))
	End If
End Sub

#If JAVA
//The text moves one step per screen frame (Choreographer). An ObjectAnimator is not used
//because many TVs have "Animator duration scale" = 0 (developer options), and then animators
//jump straight to the end: the text would never be seen.
private android.view.View mqView;
private float mqFrom, mqTo, mqX, mqPxPerMs = 0.1f;
private boolean mqLoop = true, mqRunning, mqPaused;
private long mqLastNanos, mqFrames;

//Same tag as the B4A Log, so the phone diagnostics see these lines
private static void mqLog(String message) {
	android.util.Log.i("B4A", "[Marquee] " + message);
}

private final android.view.Choreographer.FrameCallback mqTick = new android.view.Choreographer.FrameCallback() {
	@Override
	public void doFrame(long now) {
		if (!mqRunning || mqPaused || mqView == null) return;
		mqFrames++;
		if (mqFrames == 1 || mqFrames % 300 == 0) mqLog("frame " + mqFrames + " x=" + mqX + " view=" + mqView.getWidth() + "x" + mqView.getHeight() + " shown=" + mqView.isShown() + " alpha=" + mqView.getAlpha());
		if (mqLastNanos != 0) {
			float ms = Math.min(100f, (now - mqLastNanos) / 1000000f); //no big jump after a hiccup
			float dir = mqTo >= mqFrom ? 1f : -1f;
			mqX += dir * mqPxPerMs * ms;
			boolean done = dir > 0 ? mqX >= mqTo : mqX <= mqTo;
			if (done) {
				if (mqLoop) {
					mqX = mqFrom;
				} else {
					mqX = mqTo;
					mqRunning = false;
				}
			}
			mqView.setTranslationX(mqX);
		}
		mqLastNanos = now;
		if (mqRunning) android.view.Choreographer.getInstance().postFrameCallback(this);
	}
};

public void keepScreenOn() {
	getWindow().addFlags(android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
}

public void setPixelSize(android.widget.TextView tv, float px) {
	tv.setIncludeFontPadding(false);
	tv.setTextSize(android.util.TypedValue.COMPLEX_UNIT_PX, px);
}

public float measure(android.widget.TextView tv, String text) {
	return tv.getPaint().measureText(text);
}

public void configure(android.view.View v, float from, float to, float pxPerSecond, boolean loop) {
	mqView = v;
	mqFrom = from;
	mqTo = to;
	mqPxPerMs = Math.max(0.01f, pxPerSecond / 1000f);
	mqLoop = loop;
}

public float currentX() {
	return mqRunning ? mqX : mqFrom;
}

public void playFrom(float start) {
	if (mqView == null) {
		mqLog("playFrom: no view (configure was not called)");
		return;
	}
	mqX = start;
	mqPaused = false;
	mqRunning = true;
	mqLastNanos = 0;
	mqFrames = 0;
	mqView.setTranslationX(mqX);
	mqLog("playFrom " + start + " to " + mqTo + " speed " + mqPxPerMs + " px/ms loop=" + mqLoop);
	android.view.Choreographer c = android.view.Choreographer.getInstance();
	c.removeFrameCallback(mqTick);
	c.postFrameCallback(mqTick);
}

public void pauseScroll() {
	if (mqRunning) mqPaused = true;
}

public boolean isPaused() {
	return mqRunning && mqPaused;
}

public boolean isRunning() {
	return mqRunning;
}

public void stopScroll() {
	mqLog("stopScroll");
	mqRunning = false;
	mqPaused = false;
	android.view.Choreographer.getInstance().removeFrameCallback(mqTick);
	mqX = mqFrom;
	if (mqView != null) mqView.setTranslationX(mqFrom);
}
#End If
