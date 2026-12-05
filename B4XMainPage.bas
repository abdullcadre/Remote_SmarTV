B4A=true
Group=Default Group
ModulesStructureVersion=1
Type=Class
Version=9.85
@EndOfDesignText@
#Region Shared Files
#CustomBuildAction: folders ready, %WINDIR%\System32\Robocopy.exe,"..\..\Shared Files" "..\Files"
'Ctrl + click to sync files: ide://run?file=%WINDIR%\System32\Robocopy.exe&args=..\..\Shared+Files&args=..\Files&FilesSync=True
#End Region

#Macro: Title, Export B4XPages, ide://run?File=%B4X%\Zipper.jar&Args=%PROJECT_NAME%.zip

'Smart TV Remote - main page.
'Controls an Android TV over Wi-Fi using ADB (port 5555).
'Tabs: Home (remote), Mouse (touchpad), Keyboard (phone keyboard), Mirror (TV screen).
'
'This module only builds the UI and reacts to events. The work is done by:
'  AdbClient      - ADB connection, shell commands, screenshots
'  TvDiscovery    - finds TVs on the network
'  TvStateParser  - reads mute / playback / volume / power state
'  RemoteButton   - reusable button with ripple and haptic feedback
'  KeyCodes, Theme, Lang, TvStore, SystemBars - constants and helpers

Sub Class_Globals
	Private Root As B4XView
	Private xui As XUI

	Private adb As AdbClient
	Private discovery As TvDiscovery
	Private tvState As TvState
	Private stateTimer As Timer
	Private stateQuerySince As Long
	Private Const STATE_TAG As String = "state"

	'Layout
	Private scale As Float 'remote design is 360 x 700 dip, scaled to fit
	Private insetTop, insetBottom, navHeight, pageHeight As Int

	'Connection
	Private isConnecting As Boolean
	Private autoPick As Boolean
	Private currentTv As TvDevice
	Private devices As List

	'Tabs
	Private Const TAB_HOME As Int = 0
	Private Const TAB_MOUSE As Int = 1
	Private Const TAB_KEYBOARD As Int = 2
	Private Const TAB_MIRROR As Int = 3
	Private currentTab As Int
	Private pages(4) As B4XView
	Private navButtons(4) As RemoteButton
	Private navIcons(4) As B4XView
	Private navLabels(4) As B4XView

	'Home (remote)
	Private remotePanel As B4XView
	Private chipDot, chipName, lblStatus, lblVolume As B4XView
	Private dpadPanel, numPadPanel As B4XView
	Private btnModeDpad, btnModeNum, btnPower, btnMute, btnPlay As RemoteButton

	'Mouse (touchpad)
	Private touchPad, touchDot As B4XView
	Private touchX, touchY As Float
	Private touchMoved As Boolean
	Private touchDownTime As Long

	'Keyboard
	Private txtKeyboard As B4XView
	Private ignoreTextChange As Boolean

	'Mirror
	Private mirrorBox, mirrorImage, mirrorTouch, lblMirror As B4XView
	Private frameWidth, frameHeight As Int
	Private mirrorBusy As Boolean
	Private mirrorDownX, mirrorDownY As Float

	'TV picker
	Private picker, lblPicker, pickerRows, txtManualIp As B4XView

	'Apps opened by the shortcut buttons
	Private Const PKG_YOUTUBE As String = "com.google.android.youtube.tv"
	Private Const PKG_NETFLIX As String = "com.netflix.ninja"
	Private Const PKG_PRIME As String = "com.amazon.amazonvideo.livingroom"
End Sub

Public Sub Initialize
	#If B4J
	xui.SetDataFolder("SmartTVRemote")
	#End If
	Lang.Load
	devices.Initialize
	tvState = TvStateParser.NewState
	currentTv = TvStore.CreateDevice("", "")
	adb.Initialize(Me, "Tv")
	discovery.Initialize(Me, "Discovery")
	stateTimer.Initialize("StateTimer", 3000)
End Sub

Private Sub B4XPage_Created (Root1 As B4XView)
	Root = Root1
	Root.Color = Theme.BACKGROUND
	B4XPages.SetTitle(Me, Lang.Get("app_title"))

	SystemBars.ApplyDark(Root, Theme.BACKGROUND)
	#If B4A
	Sleep(100) 'wait until the window knows the size of the system bars
	#End If
	Dim insets() As Int = SystemBars.GetInsets(Root)
	insetTop = insets(0)
	insetBottom = insets(1)

	navHeight = 76dip
	pageHeight = Root.Height - insetTop - insetBottom - navHeight
	scale = Min(Root.Width / 360dip, pageHeight / 700dip)

	For i = 0 To 3
		pages(i) = xui.CreatePanel("")
		Root.AddView(pages(i), 0, insetTop, Root.Width, pageHeight)
	Next
	BuildRemote(pages(TAB_HOME))
	BuildTouchPad(pages(TAB_MOUSE))
	BuildKeyboard(pages(TAB_KEYBOARD))
	BuildMirror(pages(TAB_MIRROR))
	BuildNavigation
	BuildPicker
	SetNumericMode(False)
	SelectTab(TAB_HOME)
	UpdateConnectionUI
	UpdateStateIcons

	'Auto connect: last TV used, otherwise search the network
	Dim last As TvDevice = TvStore.LoadLast
	If last.Ip <> "" Then
		Connect(last)
	Else
		ShowPicker(True)
	End If
End Sub

Private Sub B4XPage_Background
	adb.Close
	isConnecting = False
	mirrorBusy = False
	stateTimer.Enabled = False
	If chipName.IsInitialized Then UpdateConnectionUI
End Sub

Private Sub B4XPage_Foreground
	If adb.IsConnected = False And isConnecting = False And currentTv.Ip <> "" Then Connect(currentTv)
End Sub

'================ UI helpers ================

'Converts a remote design value (dip on a 360 wide screen) to pixels.
Private Sub S (Value As Float) As Int
	Return Value * 1dip * scale
End Sub

'Creates a RemoteButton in pixels. All buttons raise Key_Click.
Private Sub NewButton (Parent As B4XView, Left As Int, Top As Int, Width As Int, Height As Int, Action As String, Flat As Boolean) As RemoteButton
	Dim b As RemoteButton
	b.Initialize(Me, "Key")
	b.Create(Parent, Left, Top, Width, Height, Action, Flat)
	Return b
End Sub

'Creates a RemoteButton using remote design coordinates.
Private Sub AddKey (Parent As B4XView, Left As Int, Top As Int, Width As Int, Height As Int, Action As String, Flat As Boolean) As RemoteButton
	Return NewButton(Parent, S(Left), S(Top), S(Width), S(Height), Action, Flat)
End Sub

Private Sub KeyAction (Code As Int) As String
	Return "key:" & Code
End Sub

Private Sub NewLabel (Text As String, Size As Float, Bold As Boolean, Color As Int) As B4XView
	Dim l As Label
	l.Initialize("")
	Dim x As B4XView = l
	If Bold Then x.Font = xui.CreateDefaultBoldFont(Size) Else x.Font = xui.CreateDefaultFont(Size)
	x.Text = Text
	x.TextColor = Color
	x.SetTextAlignment("CENTER", "CENTER")
	#If B4J
	Dim jo As JavaObject = l
	jo.RunMethod("setMouseTransparent", Array(True))
	#End If
	Return x
End Sub

Private Sub NewIconLabel (CodePoint As Int, Size As Float, Color As Int) As B4XView
	Dim x As B4XView = NewLabel(Chr(CodePoint), Size, False, Color)
	x.Font = xui.CreateMaterialIcons(Size)
	Return x
End Sub

Private Sub NewTextField (EventName As String, Hint As String) As B4XView
	#If B4A
	Dim et As EditText
	et.Initialize(EventName)
	et.SingleLine = True
	et.Hint = Hint
	et.HintColor = Theme.MUTED
	et.TextSize = 16
	Dim x As B4XView = et
	#Else
	Dim tf As TextField
	tf.Initialize(EventName)
	tf.PromptText = Hint
	Dim x As B4XView = tf
	#End If
	x.TextColor = Theme.TEXT
	x.SetColorAndBorder(Theme.SURFACE, 1dip, Theme.BORDER, 16dip)
	Return x
End Sub

Private Sub AddTitle (Parent As B4XView, Text As String)
	Dim t As B4XView = NewLabel(Text, 22, True, Theme.TEXT)
	t.SetTextAlignment("CENTER", "LEFT")
	Parent.AddView(t, 20dip, 8dip, Parent.Width - 40dip, 44dip)
End Sub

'Adds a rounded background panel (used for the D-pad ring and the VOL / CH rockers).
Private Sub AddSurface (Parent As B4XView, Left As Int, Top As Int, Width As Int, Height As Int) As B4XView
	Dim p As B4XView = xui.CreatePanel("")
	Parent.AddView(p, Left, Top, Width, Height)
	p.SetColorAndBorder(Theme.SURFACE, 1dip, Theme.BORDER, Min(Width, Height) / 2)
	Return p
End Sub

'Short haptic feedback (Android only).
Private Sub Vibrate (View As B4XView)
	#If B4A
	Dim jo As JavaObject = View
	jo.RunMethod("performHapticFeedback", Array(1))
	#End If
End Sub

Private Sub Tr (Key As String) As String
	Return Lang.Get(Key)
End Sub

'================ Home (remote) ================

Private Sub BuildRemote (Page As B4XView)
	remotePanel = xui.CreatePanel("")
	Page.AddView(remotePanel, (Page.Width - S(360)) / 2, (Page.Height - S(700)) / 2, S(360), S(700))
	Dim p As B4XView = remotePanel
	Dim icon As Float = 26 * scale

	'--- Top bar: power, connected TV, mute
	btnPower = AddKey(p, 16, 16, 56, 56, KeyAction(KeyCodes.POWER_BUTTON), False).SetIcon(0xE8AC, icon)

	Dim chip As RemoteButton = AddKey(p, 84, 16, 192, 56, "picker", False)
	chipDot = xui.CreatePanel("")
	chip.Base.AddView(chipDot, S(18), (chip.Base.Height - S(10)) / 2, S(10), S(10))
	chipName = NewLabel("", 14 * scale, True, Theme.TEXT)
	chipName.SetTextAlignment("CENTER", "LEFT")
	chip.Base.AddView(chipName, S(36), 0, chip.Base.Width - S(46), chip.Base.Height)

	btnMute = AddKey(p, 288, 16, 56, 56, KeyAction(KeyCodes.VOLUME_MUTE), False).SetIcon(0xE050, icon)

	'--- D-pad area with the corner keys
	dpadPanel = xui.CreatePanel("")
	p.AddView(dpadPanel, 0, S(90), S(360), S(250))
	AddCornerKey(dpadPanel, 16, 6, "SETUP", KeyCodes.SETTINGS)
	AddCornerKey(dpadPanel, 284, 6, "SOURCE", KeyCodes.TV_INPUT)
	AddCornerKey(dpadPanel, 16, 184, "EXIT", KeyCodes.ESCAPE)
	AddCornerKey(dpadPanel, 284, 184, "CH-LIST", KeyCodes.GUIDE)

	Dim ring As B4XView = AddSurface(dpadPanel, S(65), S(5), S(230), S(230))
	AddKey(ring, 80, 4, 70, 66, KeyAction(KeyCodes.DPAD_UP), True).SetIcon(0xE316, icon)
	AddKey(ring, 80, 160, 70, 66, KeyAction(KeyCodes.DPAD_DOWN), True).SetIcon(0xE313, icon)
	AddKey(ring, 4, 80, 66, 70, KeyAction(KeyCodes.DPAD_LEFT), True).SetIcon(0xE314, icon)
	AddKey(ring, 160, 80, 66, 70, KeyAction(KeyCodes.DPAD_RIGHT), True).SetIcon(0xE315, icon)
	AddKey(ring, 67, 67, 96, 96, KeyAction(KeyCodes.DPAD_CENTER), False).SetCaption("OK", 22 * scale, True).SetBackground(Theme.SURFACE_DARK)

	'--- Numeric keypad (alternates with the D-pad)
	numPadPanel = xui.CreatePanel("")
	p.AddView(numPadPanel, 0, S(90), S(360), S(250))
	Dim labels() As String = Array As String("1", "2", "3", "4", "5", "6", "7", "8", "9", "DEL", "0", "OK")
	Dim codes() As Int = Array As Int(KeyCodes.Digit(1), KeyCodes.Digit(2), KeyCodes.Digit(3), _
		KeyCodes.Digit(4), KeyCodes.Digit(5), KeyCodes.Digit(6), KeyCodes.Digit(7), KeyCodes.Digit(8), _
		KeyCodes.Digit(9), KeyCodes.DEL, KeyCodes.Digit(0), KeyCodes.DPAD_CENTER)
	For i = 0 To 11
		Dim col As Int = i Mod 3
		Dim row As Int = Floor(i / 3)
		AddKey(numPadPanel, 56 + col * 84, 6 + row * 60, 76, 52, KeyAction(codes(i)), False).SetCaption(labels(i), 18 * scale, True)
	Next

	'--- Mode selector: D-pad / 123
	Dim pill As B4XView = AddSurface(p, S(110), S(350), S(140), S(42))
	btnModeDpad = AddKey(pill, 4, 4, 64, 34, "mode:dpad", True).SetIcon(0xE30F, icon)
	btnModeNum = AddKey(pill, 72, 4, 64, 34, "mode:num", True).SetCaption("123", 14 * scale, True)

	'--- Volume, home, play/pause, back, channels
	Dim vol As B4XView = AddSurface(p, S(40), S(410), S(64), S(170))
	AddKey(vol, 0, 0, 64, 60, KeyAction(KeyCodes.VOLUME_UP), True).SetIcon(0xE145, icon)
	lblVolume = NewLabel(Tr("vol"), 12 * scale, True, Theme.MUTED)
	vol.AddView(lblVolume, 0, S(60), S(64), S(50))
	AddKey(vol, 0, 110, 64, 60, KeyAction(KeyCodes.VOLUME_DOWN), True).SetIcon(0xE15B, icon)

	AddKey(p, 118, 410, 56, 56, KeyAction(KeyCodes.HOME), False).SetIcon(0xE88A, icon)
	btnPlay = AddKey(p, 186, 410, 56, 56, KeyAction(KeyCodes.MEDIA_PLAY_PAUSE), False).SetIcon(0xE037, icon)
	AddKey(p, 118, 500, 124, 70, KeyAction(KeyCodes.BACK), False).SetIcon(0xE166, icon)

	Dim ch As B4XView = AddSurface(p, S(256), S(410), S(64), S(170))
	AddKey(ch, 0, 0, 64, 60, KeyAction(KeyCodes.CHANNEL_UP), True).SetIcon(0xE316, icon)
	ch.AddView(NewLabel(Tr("ch"), 12 * scale, True, Theme.MUTED), 0, S(60), S(64), S(50))
	AddKey(ch, 0, 110, 64, 60, KeyAction(KeyCodes.CHANNEL_DOWN), True).SetIcon(0xE313, icon)

	'--- App shortcuts
	AddKey(p, 16, 600, 104, 50, "app:" & PKG_YOUTUBE, False).SetCaption("YouTube", 14 * scale, True).SetTextColor(Theme.YOUTUBE)
	AddKey(p, 128, 600, 104, 50, "app:" & PKG_NETFLIX, False).SetCaption("NETFLIX", 15 * scale, True).SetTextColor(Theme.NETFLIX)
	AddKey(p, 240, 600, 104, 50, "app:" & PKG_PRIME, False).SetCaption("prime video", 14 * scale, True).SetTextColor(Theme.PRIME_VIDEO)

	'--- Status line
	lblStatus = NewLabel("", 12 * scale, False, Theme.MUTED)
	p.AddView(lblStatus, S(16), S(660), S(328), S(30))
End Sub

Private Sub AddCornerKey (Parent As B4XView, Left As Int, Top As Int, Text As String, Code As Int)
	AddKey(Parent, Left, Top, 60, 60, KeyAction(Code), False).SetCaption(Text, 10 * scale, True)
End Sub

Private Sub SetNumericMode (Numeric As Boolean)
	dpadPanel.Visible = Not(Numeric)
	numPadPanel.Visible = Numeric
	If Numeric Then
		btnModeNum.SetBackground(Theme.BORDER)
		btnModeDpad.SetBackground(xui.Color_Transparent)
	Else
		btnModeDpad.SetBackground(Theme.BORDER)
		btnModeNum.SetBackground(xui.Color_Transparent)
	End If
End Sub

'================ Mouse (touchpad) ================

Private Sub BuildTouchPad (Page As B4XView)
	AddTitle(Page, Tr("touchpad_title"))
	Dim w As Int = Page.Width
	Dim h As Int = Page.Height

	touchPad = xui.CreatePanel("TouchPad")
	Page.AddView(touchPad, 16dip, 60dip, w - 32dip, h - 60dip - 92dip)
	touchPad.SetColorAndBorder(Theme.SURFACE, 1dip, Theme.BORDER, 28dip)
	touchPad.AddView(NewIconLabel(0xE913, 48, Theme.MUTED), 0, touchPad.Height / 2 - 60dip, touchPad.Width, 60dip)
	touchPad.AddView(NewLabel(Tr("touchpad_hint"), 14, False, Theme.MUTED), 16dip, touchPad.Height / 2, touchPad.Width - 32dip, 50dip)

	touchDot = xui.CreatePanel("")
	touchPad.AddView(touchDot, 0, 0, 48dip, 48dip)
	touchDot.SetColorAndBorder(Theme.RIPPLE, 0, 0, 24dip)
	touchDot.Visible = False

	Dim bw As Int = (w - 32dip - 24dip) / 3
	Dim by As Int = h - 76dip
	NewButton(Page, 16dip, by, bw, 60dip, KeyAction(KeyCodes.BACK), False).SetIcon(0xE166, 26)
	NewButton(Page, 16dip + bw + 12dip, by, bw, 60dip, KeyAction(KeyCodes.HOME), False).SetIcon(0xE88A, 26)
	NewButton(Page, 16dip + 2 * (bw + 12dip), by, bw, 60dip, KeyAction(KeyCodes.MENU), False).SetIcon(0xE5D2, 26)
End Sub

'Swipe = D-pad direction (repeats while moving), tap = OK, long press = Back.
Private Sub TouchPad_Touch (Action As Int, X As Float, Y As Float)
	Dim threshold As Int = 36dip
	Select Action
		Case touchPad.TOUCH_ACTION_DOWN
			touchX = X
			touchY = Y
			touchMoved = False
			touchDownTime = DateTime.Now
			MoveTouchDot(X, Y)
			touchDot.Visible = True
		Case touchPad.TOUCH_ACTION_MOVE
			MoveTouchDot(X, Y)
			Dim dx As Float = X - touchX
			Dim dy As Float = Y - touchY
			If Abs(dx) > threshold Or Abs(dy) > threshold Then
				If Abs(dx) > Abs(dy) Then
					If dx > 0 Then SendKey(KeyCodes.DPAD_RIGHT) Else SendKey(KeyCodes.DPAD_LEFT)
				Else
					If dy > 0 Then SendKey(KeyCodes.DPAD_DOWN) Else SendKey(KeyCodes.DPAD_UP)
				End If
				Vibrate(touchPad)
				touchX = X
				touchY = Y
				touchMoved = True
			End If
		Case touchPad.TOUCH_ACTION_UP
			touchDot.SetVisibleAnimated(200, False)
			If touchMoved = False Then
				Vibrate(touchPad)
				If DateTime.Now - touchDownTime > 600 Then SendKey(KeyCodes.BACK) Else SendKey(KeyCodes.DPAD_CENTER)
			End If
	End Select
End Sub

Private Sub MoveTouchDot (X As Float, Y As Float)
	touchDot.SetLayoutAnimated(0, X - 24dip, Y - 24dip, 48dip, 48dip)
End Sub

'================ Keyboard ================

Private Sub BuildKeyboard (Page As B4XView)
	AddTitle(Page, Tr("keyboard_title"))
	Dim w As Int = Page.Width

	txtKeyboard = NewTextField("KeyboardText", Tr("keyboard_placeholder"))
	Page.AddView(txtKeyboard, 16dip, 60dip, w - 32dip, 60dip)

	Dim hint As B4XView = NewLabel(Tr("keyboard_hint"), 13, False, Theme.MUTED)
	hint.SetTextAlignment("TOP", "LEFT")
	Page.AddView(hint, 20dip, 128dip, w - 40dip, 44dip)

	Dim bw As Int = (w - 32dip - 24dip) / 3
	NewButton(Page, 16dip, 182dip, bw, 60dip, KeyAction(KeyCodes.DEL), False).SetIcon(0xE14A, 26)
	NewButton(Page, 16dip + bw + 12dip, 182dip, bw, 60dip, KeyAction(KeyCodes.SPACE), False).SetCaption(Tr("space"), 15, True)
	NewButton(Page, 16dip + 2 * (bw + 12dip), 182dip, bw, 60dip, KeyAction(KeyCodes.ENTER), False).SetIcon(0xE31B, 26)

	Dim show As RemoteButton = NewButton(Page, 16dip, 256dip, w - 32dip, 56dip, "keyboard:show", False)
	show.SetBackground(Theme.ACCENT).SetCaption(Tr("open_keyboard"), 15, True).SetTextColor(xui.Color_White)
End Sub

Private Sub KeyboardText_TextChanged (Old As String, New As String)
	If ignoreTextChange Then Return
	TypeDifference(Old, New)
End Sub

#If B4A
Private Sub KeyboardText_EnterPressed
	SendKey(KeyCodes.ENTER)
	ClearKeyboardText
End Sub
#Else
Private Sub KeyboardText_Action
	SendKey(KeyCodes.ENTER)
	ClearKeyboardText
End Sub
#End If

'Sends only the change: deletes what was removed and types what was added.
'This keeps backspace and auto-correct in sync with the TV.
Private Sub TypeDifference (Old As String, New As String)
	Dim same As Int = 0
	Do While same < Old.Length And same < New.Length
		If Old.CharAt(same) <> New.CharAt(same) Then Exit
		same = same + 1
	Loop
	Dim cmd As StringBuilder
	cmd.Initialize
	For i = 1 To Old.Length - same
		If cmd.Length > 0 Then cmd.Append("; ")
		cmd.Append("input keyevent ").Append(KeyCodes.DEL)
	Next
	Dim added As String = New.SubString(same)
	If added.Length > 0 Then
		If cmd.Length > 0 Then cmd.Append("; ")
		cmd.Append("input text ").Append(adb.QuoteText(added))
	End If
	If cmd.Length > 0 Then RunShell(cmd.ToString)
End Sub

Private Sub ClearKeyboardText
	ignoreTextChange = True
	txtKeyboard.Text = ""
	ignoreTextChange = False
End Sub

Private Sub ShowKeyboard
	Sleep(150)
	txtKeyboard.RequestFocus
	#If B4A
	Dim ctxt As JavaObject
	ctxt.InitializeContext
	Dim imm As JavaObject = ctxt.RunMethod("getSystemService", Array("input_method"))
	imm.RunMethod("showSoftInput", Array(txtKeyboard, 0))
	#End If
End Sub

Private Sub HideKeyboard
	#If B4A
	Dim ctxt As JavaObject
	ctxt.InitializeContext
	Dim imm As JavaObject = ctxt.RunMethod("getSystemService", Array("input_method"))
	Dim v As JavaObject = txtKeyboard
	imm.RunMethod("hideSoftInputFromWindow", Array(v.RunMethod("getWindowToken", Null), 0))
	#End If
End Sub

'================ Mirror ================

Private Sub BuildMirror (Page As B4XView)
	AddTitle(Page, Tr("mirror_title"))
	Dim w As Int = Page.Width
	Dim h As Int = Page.Height

	lblMirror = NewLabel("", 13, False, Theme.MUTED)
	lblMirror.SetTextAlignment("CENTER", "LEFT")
	Page.AddView(lblMirror, 20dip, 50dip, w - 40dip, 30dip)

	mirrorBox = AddSurface(Page, 16dip, 86dip, w - 32dip, h - 86dip - 16dip)
	mirrorBox.SetColorAndBorder(Theme.SURFACE, 1dip, Theme.BORDER, 20dip)

	Dim iv As ImageView
	iv.Initialize("")
	mirrorImage = iv
	mirrorBox.AddView(mirrorImage, 0, 0, 0, 0)

	mirrorTouch = xui.CreatePanel("MirrorTouch")
	mirrorBox.AddView(mirrorTouch, 0, 0, 0, 0)
End Sub

Private Sub RequestFrame
	If mirrorBusy Or adb.IsConnected = False Or currentTab <> TAB_MIRROR Then Return
	mirrorBusy = True
	adb.CaptureScreen
End Sub

Private Sub Tv_Screenshot (Png() As Byte)
	mirrorBusy = False
	If currentTab <> TAB_MIRROR Then Return
	If Png.Length > 100 Then
		Try
			ShowFrame(Png)
			lblMirror.Text = Tr("mirror_hint")
		Catch
			Log(LastException)
			lblMirror.Text = Tr("mirror_error")
		End Try
	End If
	Sleep(150)
	RequestFrame
End Sub

'Shows the PNG centred in the mirror box, keeping the aspect ratio.
Private Sub ShowFrame (Png() As Byte)
	Dim stream As InputStream
	stream.InitializeFromBytesArray(Png, 0, Png.Length)
	#If B4A
	Dim b As Bitmap
	b.Initialize2(stream)
	Dim bmp As B4XBitmap = b
	#Else
	Dim img As Image
	img.Initialize2(stream)
	Dim bmp As B4XBitmap = img
	#End If
	stream.Close
	frameWidth = bmp.Width
	frameHeight = bmp.Height
	Dim ratio As Float = Min((mirrorBox.Width - 16dip) / frameWidth, (mirrorBox.Height - 16dip) / frameHeight)
	Dim iw As Int = frameWidth * ratio
	Dim ih As Int = frameHeight * ratio
	Dim il As Int = (mirrorBox.Width - iw) / 2
	Dim itop As Int = (mirrorBox.Height - ih) / 2
	mirrorImage.SetLayoutAnimated(0, il, itop, iw, ih)
	mirrorTouch.SetLayoutAnimated(0, il, itop, iw, ih)
	mirrorImage.SetBitmap(bmp)
End Sub

'Tap on the image = tap on the TV; drag = swipe.
Private Sub MirrorTouch_Touch (Action As Int, X As Float, Y As Float)
	If frameWidth = 0 Then Return
	If Action = mirrorTouch.TOUCH_ACTION_DOWN Then
		mirrorDownX = X
		mirrorDownY = Y
	Else If Action = mirrorTouch.TOUCH_ACTION_UP Then
		Dim k As Float = frameWidth / mirrorTouch.Width
		Dim x1 As Int = mirrorDownX * k
		Dim y1 As Int = mirrorDownY * k
		Dim x2 As Int = X * k
		Dim y2 As Int = Y * k
		Vibrate(mirrorTouch)
		If Abs(X - mirrorDownX) < 12dip And Abs(Y - mirrorDownY) < 12dip Then
			RunShell("input tap " & x1 & " " & y1)
		Else
			RunShell("input swipe " & x1 & " " & y1 & " " & x2 & " " & y2 & " 250")
		End If
	End If
End Sub

'================ Bottom navigation ================

Private Sub BuildNavigation
	Dim nav As B4XView = AddSurface(Root, 16dip, insetTop + pageHeight + 6dip, Root.Width - 32dip, navHeight - 14dip)
	Dim icons() As Int = Array As Int(0xE88A, 0xE323, 0xE312, 0xE307)
	Dim names() As String = Array As String(Tr("tab_home"), Tr("tab_mouse"), Tr("tab_keyboard"), Tr("tab_mirror"))
	Dim tw As Int = nav.Width / 4
	For i = 0 To 3
		Dim b As RemoteButton = NewButton(nav, i * tw + 4dip, 4dip, tw - 8dip, nav.Height - 8dip, "tab:" & i, True)
		Dim icon As B4XView = NewIconLabel(icons(i), 24, Theme.TEXT)
		b.Base.AddView(icon, 0, 4dip, b.Base.Width, b.Base.Height * 0.55)
		Dim caption As B4XView = NewLabel(names(i), 11, True, Theme.TEXT)
		b.Base.AddView(caption, 0, b.Base.Height * 0.55, b.Base.Width, b.Base.Height * 0.4)
		navButtons(i) = b
		navIcons(i) = icon
		navLabels(i) = caption
	Next
End Sub

Private Sub SelectTab (Index As Int)
	Dim previous As Int = currentTab
	currentTab = Index
	For i = 0 To 3
		pages(i).Visible = (i = Index)
		Dim selected As Boolean = (i = Index)
		If selected Then
			navButtons(i).SetBackground(Theme.BORDER)
			navIcons(i).TextColor = Theme.ACCENT
			navLabels(i).TextColor = Theme.ACCENT
		Else
			navButtons(i).SetBackground(xui.Color_Transparent)
			navIcons(i).TextColor = Theme.TEXT
			navLabels(i).TextColor = Theme.TEXT
		End If
	Next
	If Index = TAB_KEYBOARD Then
		ShowKeyboard
	Else If previous = TAB_KEYBOARD Then
		HideKeyboard
	End If
	If Index = TAB_MIRROR Then
		If adb.IsConnected Then lblMirror.Text = Tr("mirror_loading") Else lblMirror.Text = Tr("mirror_connect_first")
		mirrorBusy = False
		RequestFrame
	End If
End Sub

'================ TV picker ================

Private Sub BuildPicker
	picker = xui.CreatePanel("Picker")
	Root.AddView(picker, 0, 0, Root.Width, Root.Height)
	picker.Color = Theme.OVERLAY

	Dim card As B4XView = xui.CreatePanel("")
	picker.AddView(card, (Root.Width - S(360)) / 2, insetTop + (pageHeight - S(700)) / 2, S(360), S(700))

	Dim title As B4XView = NewLabel(Tr("picker_title"), 22 * scale, True, Theme.TEXT)
	title.SetTextAlignment("CENTER", "LEFT")
	card.AddView(title, S(16), S(30), S(328), S(44))

	lblPicker = NewLabel("", 13 * scale, False, Theme.MUTED)
	lblPicker.SetTextAlignment("CENTER", "LEFT")
	card.AddView(lblPicker, S(16), S(74), S(328), S(36))

	pickerRows = xui.CreatePanel("")
	card.AddView(pickerRows, S(16), S(116), S(328), S(360))

	AddKey(card, 16, 486, 328, 52, "picker:scan", False).SetCaption(Tr("scan_again"), 14 * scale, True)

	txtManualIp = NewTextField("", Tr("manual_ip_hint"))
	card.AddView(txtManualIp, S(16), S(552), S(220), S(52))
	AddKey(card, 244, 552, 100, 52, "picker:manual", False).SetBackground(Theme.ACCENT).SetCaption(Tr("connect"), 14 * scale, True).SetTextColor(xui.Color_White)

	AddKey(card, 16, 618, 328, 48, "picker:close", True).SetCaption(Tr("close"), 14 * scale, True)
	picker.Visible = False
End Sub

Private Sub Picker_Touch (Action As Int, X As Float, Y As Float)
	'Blocks touches on the remote behind the picker.
End Sub

Private Sub ShowPicker (AutoConnect As Boolean)
	If currentTab = TAB_KEYBOARD Then HideKeyboard
	picker.Visible = True
	picker.BringToFront
	txtManualIp.Text = currentTv.Ip
	autoPick = AutoConnect
	If devices.Size = 0 Or AutoConnect Then StartScan
End Sub

Private Sub StartScan
	If discovery.IsScanning Then Return
	devices.Clear
	pickerRows.RemoveAllViews
	lblPicker.Text = Tr("scanning")
	discovery.Scan(adb.DEFAULT_PORT)
End Sub

Private Sub Discovery_DeviceFound (Ip As String, Name As String)
	If Name = "" Then Name = Tr("default_tv_name")
	Dim d As TvDevice = TvStore.CreateDevice(Ip, Name)
	devices.Add(d)
	Dim index As Int = devices.Size - 1
	If index >= 5 Then Return 'room for 5 rows
	Dim row As RemoteButton = AddKey(pickerRows, 0, index * 72, 328, 64, "device:" & index, False)
	row.Base.AddView(NewIconLabel(0xE333, 26 * scale, Theme.TEXT), S(8), 0, S(48), row.Base.Height)
	Dim info As B4XView = NewLabel(Name & CRLF & Ip, 14 * scale, True, Theme.TEXT)
	info.SetTextAlignment("CENTER", "LEFT")
	row.Base.AddView(info, S(60), 0, row.Base.Width - S(70), row.Base.Height)
	If Ip = currentTv.Ip Then row.SetBackground(Theme.BORDER)
End Sub

Private Sub Discovery_ScanCompleted (Count As Int)
	Select Count
		Case 0
			lblPicker.Text = Tr("no_tv_found")
		Case 1
			lblPicker.Text = Tr("one_tv_found")
		Case Else
			lblPicker.Text = Lang.Format("many_tvs_found", Array As String(Count))
	End Select
	'Only one TV on the network: connect to it automatically
	If Count = 1 And autoPick And adb.IsConnected = False And isConnecting = False Then Connect(devices.Get(0))
End Sub

Private Sub UpdateConnectionUI
	If adb.IsConnected Then
		chipDot.SetColorAndBorder(Theme.GREEN, 0, 0, S(5))
		chipName.Text = currentTv.Name
	Else If isConnecting Then
		chipDot.SetColorAndBorder(Theme.YELLOW, 0, 0, S(5))
		chipName.Text = Tr("connecting")
	Else
		chipDot.SetColorAndBorder(Theme.MUTED, 0, 0, S(5))
		chipName.Text = Tr("choose_tv")
	End If
End Sub

'================ Actions ================

Private Sub Key_Click (Button As RemoteButton)
	'Actions have the form "verb:argument", e.g. "key:22", "tab:1", "app:<package>".
	Dim verb As String = Button.Action
	Dim arg As String = ""
	Dim i As Int = verb.IndexOf(":")
	If i >= 0 Then
		arg = verb.SubString(i + 1)
		verb = verb.SubString2(0, i)
	End If
	Select verb
		Case "key"
			SendKey(arg)
			AfterKey(arg)
		Case "app"
			If EnsureConnected Then adb.LaunchApp(arg)
		Case "tab"
			SelectTab(arg)
		Case "mode"
			SetNumericMode(arg = "num")
		Case "keyboard"
			ShowKeyboard
		Case "device"
			Connect(devices.Get(arg))
		Case "picker"
			HandlePickerAction(arg)
	End Select
End Sub

Private Sub HandlePickerAction (Command As String)
	Select Command
		Case ""
			ShowPicker(False)
		Case "scan"
			autoPick = False
			StartScan
		Case "manual"
			Dim ip As String = txtManualIp.Text.Trim
			If ip = "" Then
				lblPicker.Text = Tr("enter_ip")
			Else
				Connect(TvStore.CreateDevice(ip, Lang.Format("tv_with_ip", Array As String(ip))))
			End If
		Case "close"
			picker.Visible = False
	End Select
End Sub

Private Sub SendKey (Code As Int)
	If EnsureConnected Then adb.SendKey(Code)
End Sub

Private Sub RunShell (Command As String)
	If EnsureConnected Then adb.Shell(Command)
End Sub

'Returns True if connected; otherwise shows the TV picker.
Private Sub EnsureConnected As Boolean
	If adb.IsConnected Then Return True
	lblStatus.Text = Tr("not_connected")
	ShowPicker(False)
	Return False
End Sub

'================ Real TV state (mute, play/pause, volume, power) ================

Private Sub QueryState
	If adb.IsConnected = False Then Return
	If stateQuerySince > 0 And DateTime.Now - stateQuerySince < 6000 Then Return
	stateQuerySince = DateTime.Now
	adb.Query(TvStateParser.QUERY_COMMAND, STATE_TAG)
End Sub

Private Sub StateTimer_Tick
	If currentTab = TAB_HOME Then QueryState
End Sub

Private Sub Tv_QueryResult (Tag As String, Output As String)
	If Tag <> STATE_TAG Then Return
	stateQuerySince = 0
	TvStateParser.Parse(Output, tvState)
	UpdateStateIcons
End Sub

'Shows the current state: mute icon, play/pause icon, volume level and power colour.
Private Sub UpdateStateIcons
	If btnMute.IsInitialized = False Then Return
	If tvState.Muted = 1 Then
		btnMute.SetIcon(0xE04F, 26 * scale).SetTextColor(Theme.RED) 'volume_off
	Else
		btnMute.SetIcon(0xE050, 26 * scale).SetTextColor(Theme.TEXT) 'volume_up
	End If

	If tvState.Playing = 1 Then
		btnPlay.SetIcon(0xE034, 26 * scale) 'pause: something is playing
	Else
		btnPlay.SetIcon(0xE037, 26 * scale) 'play_arrow: paused / stopped
	End If

	If tvState.Volume < 0 Then
		lblVolume.Text = Tr("vol")
	Else If tvState.Muted = 1 Then
		lblVolume.Text = Tr("vol") & CRLF & "0"
	Else
		lblVolume.Text = Tr("vol") & CRLF & tvState.Volume
	End If

	If adb.IsConnected And tvState.Awake <> 0 Then
		btnPower.SetTextColor(Theme.RED)
	Else
		btnPower.SetTextColor(Theme.MUTED)
	End If
End Sub

'Updates the icon immediately and confirms with the TV shortly after.
Private Sub AfterKey (Code As Int)
	If adb.IsConnected = False Then Return
	'Note: code module constants cannot be used in Select Case, so If is used here.
	If Code = KeyCodes.VOLUME_MUTE Then
		If tvState.Muted = 1 Then tvState.Muted = 0 Else tvState.Muted = 1
	Else If Code = KeyCodes.MEDIA_PLAY_PAUSE Then
		If tvState.Playing = 1 Then tvState.Playing = 0 Else tvState.Playing = 1
	Else If Code = KeyCodes.VOLUME_UP Or Code = KeyCodes.VOLUME_DOWN Then
		tvState.Muted = 0
		If tvState.Volume >= 0 Then
			If Code = KeyCodes.VOLUME_UP Then tvState.Volume = tvState.Volume + 1 Else tvState.Volume = Max(0, tvState.Volume - 1)
		End If
	Else If Code = KeyCodes.POWER_BUTTON Then
		If tvState.Awake = 1 Then tvState.Awake = 0 Else tvState.Awake = 1
	Else
		Return
	End If
	UpdateStateIcons
	Sleep(700)
	stateQuerySince = 0
	QueryState
End Sub

'================ Connection ================

Private Sub Connect (Device As TvDevice)
	If Device.Name = "" Then Device.Name = Lang.Format("tv_with_ip", Array As String(Device.Ip))
	adb.Close
	isConnecting = True
	mirrorBusy = False
	currentTv = Device
	lblStatus.Text = Lang.Format("connecting_to", Array As String(Device.Name, Device.Ip))
	lblPicker.Text = lblStatus.Text
	UpdateConnectionUI
	adb.Connect(Device.Ip, adb.DEFAULT_PORT, xui.DefaultFolder)
End Sub

Private Sub Tv_Connected
	isConnecting = False
	TvStore.SaveLast(currentTv)
	lblStatus.Text = Lang.Format("connected_to", Array As String(currentTv.Ip))
	picker.Visible = False
	UpdateConnectionUI
	If currentTab = TAB_MIRROR Then RequestFrame
	stateQuerySince = 0
	stateTimer.Enabled = True
	QueryState
End Sub

Private Sub Tv_Status (Code As String)
	If Code = adb.STATUS_AUTH_PROMPT Then
		lblStatus.Text = Tr("auth_prompt")
		lblPicker.Text = lblStatus.Text
	End If
End Sub

Private Sub Tv_Error (Message As String)
	Log("ADB: " & Message)
	Dim wasConnected As Boolean = (isConnecting = False)
	isConnecting = False
	mirrorBusy = False
	stateTimer.Enabled = False
	tvState = TvStateParser.NewState
	stateQuerySince = 0
	UpdateConnectionUI
	UpdateStateIcons
	If Message = adb.ERROR_AUTH_REFUSED Then
		lblStatus.Text = Tr("auth_refused")
		ShowPicker(False)
	Else If wasConnected Then
		lblStatus.Text = Tr("connection_lost")
	Else
		lblStatus.Text = Lang.Format("cannot_connect", Array As String(currentTv.Ip))
		ShowPicker(True)
	End If
End Sub
