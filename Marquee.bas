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
'this screen with "am start" commands built by MarqueeCommand. The animation is an
'Android ObjectAnimator on translationX, so it stays smooth on TV processors.
'Back on the TV remote closes it.

Sub Process_Globals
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
	Log("[Marquee] Activity_Create, FirstTime=" & FirstTime)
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
	Log("[Marquee] Activity_Resume")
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
			Apply(Command, True)
		Case "update"
			Apply(Command, False)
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

	Activity.Color = bg
	lblHint.Visible = False
	lblText.TextColor = fg
	If fontIndex <> currentFont Then
		Dim mqFont As B4XFont = MarqueeCommand.LoadFont(fontIndex, 20)
		lblText.Typeface = mqFont.ToNativeFont
	End If
	Dim px As Float = 100%y * sizePercent / 100
	native.RunMethod("setPixelSize", Array(lblText, px))
	Dim textWidth As Float = native.RunMethod("measure", Array(lblText, text))
	Dim w As Int = textWidth + 40dip
	Dim layoutChanged As Boolean = text <> currentText Or px <> currentSize Or fontIndex <> currentFont
	lblText.Text = text
	lblText.SetLayout(0, 0, w, 100%y)
	lblText.Visible = True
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

	Dim paused As Boolean = native.RunMethod("isPaused", Null)
	Dim running As Boolean = native.RunMethod("isRunning", Null)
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
private android.animation.ObjectAnimator mqAnim;
private android.view.View mqView;
private float mqFrom, mqTo, mqPxPerMs = 0.1f;
private boolean mqLoop = true;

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
	return mqView == null ? mqFrom : mqView.getTranslationX();
}

public void playFrom(float start) {
	cancelAnim();
	runFrom(start);
}

private void cancelAnim() {
	if (mqAnim != null) {
		android.animation.ObjectAnimator a = mqAnim;
		mqAnim = null;
		a.removeAllListeners();
		a.cancel();
	}
}

private void runFrom(float start) {
	if (mqView == null) return;
	long duration = (long) Math.max(1, Math.abs(mqTo - start) / mqPxPerMs);
	final android.animation.ObjectAnimator a = android.animation.ObjectAnimator.ofFloat(mqView, "translationX", start, mqTo);
	a.setInterpolator(new android.view.animation.LinearInterpolator());
	a.setDuration(duration);
	a.addListener(new android.animation.AnimatorListenerAdapter() {
		@Override
		public void onAnimationEnd(android.animation.Animator animation) {
			if (mqAnim != a) return;
			if (mqLoop) runFrom(mqFrom); else mqAnim = null;
		}
	});
	mqAnim = a;
	a.start();
}

public void pauseScroll() {
	if (mqAnim != null && android.os.Build.VERSION.SDK_INT >= 19) mqAnim.pause();
}

public boolean isPaused() {
	return mqAnim != null && android.os.Build.VERSION.SDK_INT >= 19 && mqAnim.isPaused();
}

public boolean isRunning() {
	return mqAnim != null;
}

public void stopScroll() {
	cancelAnim();
	if (mqView != null) mqView.setTranslationX(mqFrom);
}
#End If
