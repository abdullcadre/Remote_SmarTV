B4A=true
Group=UI
ModulesStructureVersion=1
Type=Class
Version=9.85
@EndOfDesignText@
'MobileRemote - phone user interface (B4A only).
'Tabs: Home (remote), Mouse (touchpad), Keyboard (phone keyboard), Files (TV <-> phone),
'Mirror (TV screen), Marquee (scrolling text on the TV). Settings and About open from the TV picker. Created by B4XMainPage, which forwards the page events.
'
'Uses: AdbClient, TvDiscovery, TvStateParser, RemoteButton, TvKeys, Theme, Lang, TvStore,
'SystemBars. Libraries: Core, B4XPages, JavaObject, Phone (ContentChooser).

Sub Class_Globals
	Private mPage As Object
	Private Root As B4XView
	Private xui As XUI
	Private native As JavaObject

	Private adb As AdbClient
	Private discovery As TvDiscovery
	Private tvState As TvState
	Private stateTimer As Timer
	Private stateQuerySince As Long
	Private Const STATE_TAG As String = "state"
	Private multicastLock As Object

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
	Private Const TAB_FILES As Int = 3
	Private Const TAB_MIRROR As Int = 4
	Private Const TAB_MARQUEE As Int = 5
	Private Const TAB_ABOUT As Int = 6 'no button in the bar: opened from the TV picker
	Private Const TAB_SETTINGS As Int = 7 'also from the TV picker
	Private Const TAB_COUNT As Int = 8
	Private ABOUT_ROW As Int = 64dip
	Private NOTE_HEIGHT As Int = 204dip
	Private Const NAV_COUNT As Int = 6
	Private currentTab As Int
	Private pages(8) As B4XView
	Private navButtons(6) As RemoteButton
	Private navIcons(6) As B4XView
	Private navLabels(6) As B4XView

	'Marquee
	Private mqSettings As MarqueeSettings
	Private txtMarquee As B4XView
	Private sbSpeed, sbSize As SeekBar
	Private lblSpeed, lblSize, lblMarqueeStatus As B4XView
	Private fgButtons, bgButtons, fontButtons As List
	Private btnLeft, btnRight, btnRepeat, btnOnce As RemoteButton
	Private marqueePlaying As Boolean
	Private marqueePending As String 'command to resend after installing the app on the TV
	Private marqueeUpdateId As Int

	'Home (remote)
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

	'Files
	Private Const FILES_TAG As String = "files"
	Private Const FILEOP_TAG As String = "fileop"
	'Marquee: command resent after installing, and the TV diagnostics (logs)
	Private Const MQ_RETRY_TAG As String = "marquee_retry"
	Private Const MQ_DIAG_TAG As String = "marquee_diag"
	Private filesPath As String = "/sdcard/"
	Private filesLoaded As Boolean
	Private lvFiles As ListView
	Private lblFilesPath, lblFilesStatus As B4XView
	Private chooser As ContentChooser
	Private isChoosingFile As Boolean
	Private savedPaths As Map 'transfer tag -> where the file was saved

	'Mirror
	Private mirrorBox, mirrorImage, mirrorTouch, lblMirror As B4XView
	Private frameWidth, frameHeight As Int
	Private mirrorBusy As Boolean
	Private mirrorDownX, mirrorDownY As Float

	'TV picker
	Private picker, lblPicker, pickerRows, txtManualIp As B4XView
	Private Const MAX_ROWS As Int = 5

	'Apps opened by the shortcut buttons
	Private Const PKG_YOUTUBE As String = "com.google.android.youtube.tv"
	Private Const PKG_NETFLIX As String = "com.netflix.ninja"
	Private Const PKG_PRIME As String = "com.amazon.amazonvideo.livingroom"
End Sub

Public Sub Initialize
	native = Me
	devices.Initialize
	savedPaths.Initialize
	tvState = TvStateParser.NewState
	currentTv = TvStore.CreateDevice("", "")
	adb.Initialize(Me, "Tv")
	discovery.Initialize(Me, "Discovery")
	stateTimer.Initialize("StateTimer", 3000)
End Sub

'Called from B4XPage_Created.
Public Sub Start (Page As Object, RootView As B4XView)
	mPage = Page
	Root = RootView
	Theme.Load
	Root.Color = Theme.BACKGROUND
	SystemBars.SetColors(Root, Theme.BACKGROUND, Theme.Dark)
	Sleep(100) 'wait until the window knows the size of the system bars
	Dim insets() As Int = SystemBars.GetInsets(Root)
	insetTop = insets(0)
	insetBottom = insets(1)
	BuildUI

	'Auto connect: last TV used, otherwise search the network
	Dim last As TvDevice = TvStore.LoadLast
	If last.Ip <> "" Then
		Connect(last)
	Else
		ShowPicker(True)
	End If
End Sub

Public Sub Background
	If isChoosingFile Then Return 'the file chooser is in front; keep the connection for the upload
	adb.Close
	isConnecting = False
	mirrorBusy = False
	stateTimer.Enabled = False
	If chipName.IsInitialized Then UpdateConnectionUI
End Sub

Public Sub Foreground
	isChoosingFile = False
	If adb.IsConnected = False And isConnecting = False And currentTv.Ip <> "" Then Connect(currentTv)
End Sub

'Builds (or rebuilds, after a language or theme change) the whole interface.
Private Sub BuildUI
	Root.RemoveAllViews
	Root.Color = Theme.BACKGROUND
	filesLoaded = False 'the list of files is a new, empty one
	B4XPages.SetTitle(mPage, Tr("app_title"))
	navHeight = 76dip
	pageHeight = Root.Height - insetTop - insetBottom - navHeight
	scale = Min(Root.Width / 360dip, pageHeight / 700dip)
	For i = 0 To TAB_COUNT - 1
		pages(i) = xui.CreatePanel("")
		Root.AddView(pages(i), 0, insetTop, Root.Width, pageHeight)
	Next
	BuildRemote(pages(TAB_HOME))
	BuildTouchPad(pages(TAB_MOUSE))
	BuildKeyboard(pages(TAB_KEYBOARD))
	BuildFiles(pages(TAB_FILES))
	BuildMirror(pages(TAB_MIRROR))
	BuildMarquee(pages(TAB_MARQUEE))
	BuildAbout(pages(TAB_ABOUT))
	BuildSettings(pages(TAB_SETTINGS))
	BuildNavigation
	BuildPicker
	SetNumericMode(False)
	SelectTab(currentTab)
	UpdateConnectionUI
	UpdateStateIcons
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
	Return x
End Sub

Private Sub NewIconLabel (CodePoint As Int, Size As Float, Color As Int) As B4XView
	Dim x As B4XView = NewLabel(Chr(CodePoint), Size, False, Color)
	x.Font = xui.CreateMaterialIcons(Size)
	Return x
End Sub

Private Sub NewTextField (EventName As String, Hint As String) As B4XView
	Dim et As EditText
	et.Initialize(EventName)
	et.SingleLine = True
	et.Hint = Hint
	et.HintColor = Theme.MUTED
	et.TextSize = 16
	Dim x As B4XView = et
	x.TextColor = Theme.TEXT
	x.SetColorAndBorder(Theme.SURFACE, 1dip, Theme.BORDER, 16dip)
	Return x
End Sub

Private Sub AddTitle (Parent As B4XView, Text As String)
	Dim t As B4XView = NewLabel(Text, 22, True, Theme.TEXT)
	t.SetTextAlignment("CENTER", "LEFT")
	Parent.AddView(t, 20dip, 8dip, Parent.Width - 40dip, 44dip)
End Sub

'Adds a rounded background panel (D-pad ring, VOL / CH rockers...).
Private Sub AddSurface (Parent As B4XView, Left As Int, Top As Int, Width As Int, Height As Int) As B4XView
	Dim p As B4XView = xui.CreatePanel("")
	Parent.AddView(p, Left, Top, Width, Height)
	p.SetColorAndBorder(Theme.SURFACE, 1dip, Theme.BORDER, Min(Width, Height) / 2)
	Return p
End Sub

'Short haptic feedback.
Private Sub Vibrate (View As B4XView)
	Dim jo As JavaObject = View
	jo.RunMethod("performHapticFeedback", Array(1))
End Sub

Private Sub Tr (Key As String) As String
	Return Lang.Get(Key)
End Sub

Private Sub FormatSize (Bytes As Long) As String
	If Bytes < 1024 Then Return Bytes & " B"
	If Bytes < 1024 * 1024 Then Return NumberFormat2(Bytes / 1024, 1, 1, 0, False) & " KB"
	If Bytes < 1024 * 1024 * 1024 Then Return NumberFormat2(Bytes / 1024 / 1024, 1, 1, 0, False) & " MB"
	Return NumberFormat2(Bytes / 1024 / 1024 / 1024, 1, 2, 0, False) & " GB"
End Sub

'================ Home (remote) ================

Private Sub BuildRemote (Page As B4XView)
	Dim p As B4XView = xui.CreatePanel("")
	Page.AddView(p, (Page.Width - S(360)) / 2, (Page.Height - S(700)) / 2, S(360), S(700))
	Dim icon As Float = 26 * scale

	'--- Top bar: power, connected TV, mute
	btnPower = AddKey(p, 16, 16, 56, 56, KeyAction(TvKeys.POWER_BUTTON), False).SetIcon(0xE8AC, icon)

	Dim chip As RemoteButton = AddKey(p, 84, 16, 192, 56, "picker", False)
	chipDot = xui.CreatePanel("")
	chip.Base.AddView(chipDot, S(18), (chip.Base.Height - S(10)) / 2, S(10), S(10))
	chipName = NewLabel("", 14 * scale, True, Theme.TEXT)
	chipName.SetTextAlignment("CENTER", "LEFT")
	chip.Base.AddView(chipName, S(36), 0, chip.Base.Width - S(46), chip.Base.Height)

	btnMute = AddKey(p, 288, 16, 56, 56, KeyAction(TvKeys.VOLUME_MUTE), False).SetIcon(0xE050, icon)

	'--- D-pad area with the corner keys
	dpadPanel = xui.CreatePanel("")
	p.AddView(dpadPanel, 0, S(90), S(360), S(250))
	AddCornerKey(dpadPanel, 16, 6, "SETUP", TvKeys.SETTINGS)
	AddCornerKey(dpadPanel, 284, 6, "SOURCE", TvKeys.TV_INPUT)
	AddCornerKey(dpadPanel, 16, 184, "EXIT", TvKeys.ESCAPE)
	AddCornerKey(dpadPanel, 284, 184, "CH-LIST", TvKeys.GUIDE)

	Dim ring As B4XView = AddSurface(dpadPanel, S(65), S(5), S(230), S(230))
	AddKey(ring, 80, 4, 70, 66, KeyAction(TvKeys.DPAD_UP), True).SetIcon(0xE316, icon)
	AddKey(ring, 80, 160, 70, 66, KeyAction(TvKeys.DPAD_DOWN), True).SetIcon(0xE313, icon)
	AddKey(ring, 4, 80, 66, 70, KeyAction(TvKeys.DPAD_LEFT), True).SetIcon(0xE314, icon)
	AddKey(ring, 160, 80, 66, 70, KeyAction(TvKeys.DPAD_RIGHT), True).SetIcon(0xE315, icon)
	AddKey(ring, 67, 67, 96, 96, KeyAction(TvKeys.DPAD_CENTER), False).SetCaption("OK", 22 * scale, True).SetBackground(Theme.SURFACE_DARK)

	'--- Numeric keypad (alternates with the D-pad)
	numPadPanel = xui.CreatePanel("")
	p.AddView(numPadPanel, 0, S(90), S(360), S(250))
	Dim labels() As String = Array As String("1", "2", "3", "4", "5", "6", "7", "8", "9", "DEL", "0", "OK")
	Dim codes() As Int = Array As Int(TvKeys.Digit(1), TvKeys.Digit(2), TvKeys.Digit(3), _
		TvKeys.Digit(4), TvKeys.Digit(5), TvKeys.Digit(6), TvKeys.Digit(7), TvKeys.Digit(8), _
		TvKeys.Digit(9), TvKeys.DEL, TvKeys.Digit(0), TvKeys.DPAD_CENTER)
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
	AddKey(vol, 0, 0, 64, 60, KeyAction(TvKeys.VOLUME_UP), True).SetIcon(0xE145, icon)
	lblVolume = NewLabel(Tr("vol"), 12 * scale, True, Theme.MUTED)
	vol.AddView(lblVolume, 0, S(60), S(64), S(50))
	AddKey(vol, 0, 110, 64, 60, KeyAction(TvKeys.VOLUME_DOWN), True).SetIcon(0xE15B, icon)

	AddKey(p, 118, 410, 56, 56, KeyAction(TvKeys.HOME), False).SetIcon(0xE88A, icon)
	btnPlay = AddKey(p, 186, 410, 56, 56, KeyAction(TvKeys.MEDIA_PLAY_PAUSE), False).SetIcon(0xE037, icon)
	AddKey(p, 118, 500, 124, 70, KeyAction(TvKeys.BACK), False).SetIcon(0xE166, icon)

	Dim ch As B4XView = AddSurface(p, S(256), S(410), S(64), S(170))
	AddKey(ch, 0, 0, 64, 60, KeyAction(TvKeys.CHANNEL_UP), True).SetIcon(0xE316, icon)
	ch.AddView(NewLabel(Tr("ch"), 12 * scale, True, Theme.MUTED), 0, S(60), S(64), S(50))
	AddKey(ch, 0, 110, 64, 60, KeyAction(TvKeys.CHANNEL_DOWN), True).SetIcon(0xE313, icon)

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
		btnModeNum.SetBackground(Theme.ACCENT_SOFT)
		btnModeDpad.SetBackground(xui.Color_Transparent)
	Else
		btnModeDpad.SetBackground(Theme.ACCENT_SOFT)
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
	NewButton(Page, 16dip, by, bw, 60dip, KeyAction(TvKeys.BACK), False).SetIcon(0xE166, 26)
	NewButton(Page, 16dip + bw + 12dip, by, bw, 60dip, KeyAction(TvKeys.HOME), False).SetIcon(0xE88A, 26)
	NewButton(Page, 16dip + 2 * (bw + 12dip), by, bw, 60dip, KeyAction(TvKeys.MENU), False).SetIcon(0xE5D2, 26)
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
					If dx > 0 Then SendKey(TvKeys.DPAD_RIGHT) Else SendKey(TvKeys.DPAD_LEFT)
				Else
					If dy > 0 Then SendKey(TvKeys.DPAD_DOWN) Else SendKey(TvKeys.DPAD_UP)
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
				If DateTime.Now - touchDownTime > 600 Then SendKey(TvKeys.BACK) Else SendKey(TvKeys.DPAD_CENTER)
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
	NewButton(Page, 16dip, 182dip, bw, 60dip, KeyAction(TvKeys.DEL), False).SetIcon(0xE14A, 26)
	NewButton(Page, 16dip + bw + 12dip, 182dip, bw, 60dip, KeyAction(TvKeys.SPACE), False).SetCaption(Tr("space"), 15, True)
	NewButton(Page, 16dip + 2 * (bw + 12dip), 182dip, bw, 60dip, KeyAction(TvKeys.ENTER), False).SetIcon(0xE31B, 26)

	Dim show As RemoteButton = NewButton(Page, 16dip, 256dip, w - 32dip, 56dip, "keyboard:show", False)
	show.SetBackground(Theme.PRIMARY).SetCaption(Tr("open_keyboard"), 15, True).SetTextColor(xui.Color_White)
End Sub

Private Sub KeyboardText_TextChanged (Old As String, New As String)
	If ignoreTextChange Then Return
	TypeDifference(Old, New)
End Sub

Private Sub KeyboardText_EnterPressed
	SendKey(TvKeys.ENTER)
	ClearKeyboardText
End Sub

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
		cmd.Append("input keyevent ").Append(TvKeys.DEL)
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
	ShowImeFor(txtKeyboard)
End Sub

Private Sub HideKeyboard
	HideImeFor(txtKeyboard)
End Sub

'Focuses View and opens the phone keyboard.
Private Sub ShowImeFor (View As B4XView)
	Sleep(150)
	View.RequestFocus
	Dim ctxt As JavaObject
	ctxt.InitializeContext
	Dim imm As JavaObject = ctxt.RunMethod("getSystemService", Array("input_method"))
	imm.RunMethod("showSoftInput", Array(View, 0))
End Sub

Private Sub HideImeFor (View As B4XView)
	Dim ctxt As JavaObject
	ctxt.InitializeContext
	Dim imm As JavaObject = ctxt.RunMethod("getSystemService", Array("input_method"))
	Dim v As JavaObject = View
	imm.RunMethod("hideSoftInputFromWindow", Array(v.RunMethod("getWindowToken", Null), 0))
End Sub

'================ Files (TV <-> phone) ================

Private Sub BuildFiles (Page As B4XView)
	AddTitle(Page, Tr("files_title"))
	Dim w As Int = Page.Width
	Dim h As Int = Page.Height

	lblFilesPath = NewLabel(filesPath, 13, False, Theme.MUTED)
	lblFilesPath.SetTextAlignment("CENTER", "LEFT")
	Page.AddView(lblFilesPath, 20dip, 50dip, w - 40dip, 26dip)

	NewButton(Page, 16dip, 82dip, 52dip, 48dip, "files:up", False).SetIcon(0xE5D8, 24)
	NewButton(Page, 76dip, 82dip, 52dip, 48dip, "files:refresh", False).SetIcon(0xE5D5, 24)
	NewButton(Page, 136dip, 82dip, 52dip, 48dip, "files:newfolder", False).SetIcon(0xE2CC, 24)
	Dim upload As RemoteButton = NewButton(Page, 196dip, 82dip, w - 212dip, 48dip, "files:upload", False)
	upload.SetBackground(Theme.PRIMARY).SetCaption(Tr("files_upload"), 15, True).SetTextColor(xui.Color_White)

	Dim lv As ListView
	lv.Initialize("FilesList")
	lv.TwoLinesLayout.ItemHeight = 60dip
	lv.TwoLinesLayout.Label.TextColor = Theme.TEXT
	lv.TwoLinesLayout.Label.TextSize = 15
	lv.TwoLinesLayout.SecondLabel.TextColor = Theme.MUTED
	lv.TwoLinesLayout.SecondLabel.TextSize = 12
	Page.AddView(lv, 16dip, 142dip, w - 32dip, h - 142dip - 64dip)
	Dim lvView As B4XView = lv
	lvView.SetColorAndBorder(Theme.SURFACE, 1dip, Theme.BORDER, 16dip)
	lvFiles = lv

	lblFilesStatus = NewLabel(Tr("files_hint_mobile"), 12, False, Theme.MUTED)
	Page.AddView(lblFilesStatus, 16dip, h - 58dip, w - 32dip, 50dip)
End Sub

Private Sub OpenFolder (Path As String)
	If EnsureConnected = False Then Return
	filesPath = Path
	lblFilesPath.Text = Path
	lvFiles.Clear
	lblFilesStatus.Text = Tr("files_loading")
	adb.ListFolder(Path, FILES_TAG)
End Sub

Private Sub Tv_FolderListed (Tag As String, Folder As AdbFolder)
	If Tag <> FILES_TAG Or Folder.Path <> filesPath Then Return
	lvFiles.Clear
	If Folder.Success = False Then
		lblFilesStatus.Text = Lang.Format("files_list_failed", Array As String(Folder.Message))
		Return
	End If
	filesLoaded = True
	For Each e As AdbFileEntry In Folder.Entries
		If e.IsFolder Or e.IsLink Then
			lvFiles.AddTwoLines2(Chr(0xD83D) & Chr(0xDCC1) & "  " & e.Name, "", e)
		Else
			lvFiles.AddTwoLines2(Chr(0xD83D) & Chr(0xDCC4) & "  " & e.Name, FormatSize(e.Size) & "  ·  " & DateTime.Date(e.Modified), e)
		End If
	Next
	If Folder.Entries.Size = 0 Then lblFilesStatus.Text = Tr("files_empty") Else lblFilesStatus.Text = Tr("files_hint_mobile")
End Sub

Private Sub FilesList_ItemLongClick (Position As Int, Value As Object)
	ShowFileOptions(Value)
End Sub

'Long press: rename or delete the item.
Private Sub ShowFileOptions (Entry As AdbFileEntry)
	Dim sf As Object = xui.Msgbox2Async(Entry.Path, Tr("files_options"), Tr("files_rename"), Tr("cancel"), Tr("files_delete"), Null)
	Wait For (sf) Msgbox_Result (Result As Int)
	If Result = xui.DialogResponse_Positive Then
		RenameEntry(Entry)
	Else If Result = xui.DialogResponse_Negative Then
		DeleteEntry(Entry)
	End If
End Sub

Private Sub RenameEntry (Entry As AdbFileEntry)
	Wait For (AskText(Tr("files_rename"), Entry.Name)) Complete (Name As String)
	If Name = "" Or Name = Entry.Name Then Return
	If adb.IsValidName(Name) = False Then
		lblFilesStatus.Text = Tr("files_invalid_name")
		Return
	End If
	adb.RenamePath(Entry.Path, adb.JoinPath(filesPath, Name), FILEOP_TAG)
End Sub

Private Sub DeleteEntry (Entry As AdbFileEntry)
	Dim sf As Object = xui.Msgbox2Async(Lang.Format("files_delete_confirm", Array As String(Entry.Name)), Tr("files_delete"), Tr("files_delete"), "", Tr("cancel"), Null)
	Wait For (sf) Msgbox_Result (Result As Int)
	If Result = xui.DialogResponse_Positive Then adb.DeletePath(Entry.Path, FILEOP_TAG)
End Sub

Private Sub NewFolder
	If EnsureConnected = False Then Return
	Wait For (AskText(Tr("files_new_folder"), "")) Complete (Name As String)
	If Name = "" Then Return
	If adb.IsValidName(Name) = False Then
		lblFilesStatus.Text = Tr("files_invalid_name")
		Return
	End If
	adb.MakeFolder(adb.JoinPath(filesPath, Name), FILEOP_TAG)
End Sub

'Small dialog with a text field. Returns the text, or "" if cancelled.
Private Sub AskText (Title As String, Value As String) As ResumableSub
	Dim dialog As B4XView = xui.CreatePanel("Picker") 'Picker_Touch blocks the touches behind it
	Root.AddView(dialog, 0, 0, Root.Width, Root.Height)
	dialog.Color = Theme.OVERLAY
	Dim cw As Int = Min(Root.Width - 32dip, 380dip)
	Dim card As B4XView = xui.CreatePanel("")
	dialog.AddView(card, (Root.Width - cw) / 2, insetTop + 90dip, cw, 196dip)
	card.SetColorAndBorder(Theme.SURFACE_DARK, 1dip, Theme.BORDER, 20dip)
	Dim t As B4XView = NewLabel(Title, 18, True, Theme.TEXT)
	t.SetTextAlignment("CENTER", "LEFT")
	card.AddView(t, 20dip, 12dip, cw - 40dip, 36dip)
	Dim field As B4XView = NewTextField("", "")
	card.AddView(field, 16dip, 56dip, cw - 32dip, 56dip)
	field.Text = Value
	Dim cancel As RemoteButton
	cancel.Initialize(Me, "Dialog")
	cancel.Create(card, cw - 272dip, 128dip, 120dip, 48dip, "cancel", True).SetCaption(Tr("cancel"), 14, True)
	Dim ok As RemoteButton
	ok.Initialize(Me, "Dialog")
	ok.Create(card, cw - 136dip, 128dip, 120dip, 48dip, "ok", False).SetBackground(Theme.PRIMARY).SetCaption(Tr("ok"), 14, True).SetTextColor(xui.Color_White)
	ShowImeFor(field)
	Wait For Dialog_Done (Accepted As Boolean)
	Dim result As String = ""
	If Accepted Then result = field.Text.Trim
	HideImeFor(field)
	dialog.RemoveViewFromParent
	Return result
End Sub

Private Sub Dialog_Click (Button As RemoteButton)
	CallSubDelayed2(Me, "Dialog_Done", Button.Action = "ok")
End Sub

Private Sub FilesList_ItemClick (Position As Int, Value As Object)
	Dim e As AdbFileEntry = Value
	If e.IsFolder Or e.IsLink Then
		OpenFolder(e.Path & "/")
	Else
		DownloadFile(e)
	End If
End Sub

'Saves a TV file in the phone's Download/SmartTVRemote folder.
Private Sub DownloadFile (Entry As AdbFileEntry)
	If EnsureConnected = False Then Return
	Try
		Dim ctxt As JavaObject
		ctxt.InitializeContext
		Dim target() As Object = native.RunMethod("openDownload", Array(ctxt, Entry.Name))
		Dim tag As String = "download:" & Entry.Name
		savedPaths.Put(tag, target(1))
		lblFilesStatus.Text = Lang.Format("files_downloading", Array As String(Entry.Name, "0%"))
		adb.Download(Entry.Path, target(0), Entry.Size, tag)
	Catch
		lblFilesStatus.Text = Lang.Format("files_failed", Array As String(LastException.Message))
	End Try
End Sub

Private Sub UploadFile
	If EnsureConnected = False Then Return
	lblFilesStatus.Text = Lang.Format("files_upload_target", Array As String(filesPath))
	chooser.Initialize("Chooser")
	isChoosingFile = True
	chooser.Show("*/*", Tr("files_upload"))
End Sub

Private Sub Chooser_Result (Success As Boolean, Dir As String, FileName As String)
	If Success = False Or EnsureConnected = False Then Return
	Try
		Dim ctxt As JavaObject
		ctxt.InitializeContext
		Dim info() As Object = native.RunMethod("queryNameSize", Array(ctxt, FileName))
		Dim name As String = info(0)
		Dim size As Long = info(1)
		Dim stream As InputStream = File.OpenInput(Dir, FileName)
		lblFilesStatus.Text = Lang.Format("files_uploading", Array As String(name, "0%"))
		adb.Upload(stream, size, adb.JoinPath(filesPath, name), "upload:" & name)
	Catch
		lblFilesStatus.Text = Lang.Format("files_failed", Array As String(LastException.Message))
	End Try
End Sub

Private Sub Tv_TransferProgress (Transfer As AdbTransfer)
	Dim progress As String
	If Transfer.Total > 0 Then
		progress = Round(Transfer.Done * 100 / Transfer.Total) & "%"
	Else
		progress = FormatSize(Transfer.Done)
	End If
	Dim name As String = TagName(Transfer.Tag)
	If Transfer.Tag = MarqueeCommand.INSTALL_TAG Then
		lblMarqueeStatus.Text = Lang.Format("marquee_installing", Array As String(progress))
	Else If Transfer.Tag.StartsWith("download:") Then
		lblFilesStatus.Text = Lang.Format("files_downloading", Array As String(name, progress))
	Else If Transfer.Tag.StartsWith("upload:") Then
		lblFilesStatus.Text = Lang.Format("files_uploading", Array As String(name, progress))
	End If
End Sub

Private Sub Tv_TransferCompleted (Transfer As AdbTransfer)
	Dim name As String = TagName(Transfer.Tag)
	If Transfer.Tag = MarqueeCommand.INSTALL_TAG Then
		MarqueeInstalled(Transfer)
		Return
	End If
	If Transfer.Success = False Then
		lblFilesStatus.Text = Lang.Format("files_failed", Array As String(Transfer.Message))
	Else If Transfer.Tag.StartsWith("download:") Then
		lblFilesStatus.Text = Lang.Format("files_saved", Array As String(savedPaths.GetDefault(Transfer.Tag, name)))
		savedPaths.Remove(Transfer.Tag)
	Else If Transfer.Tag.StartsWith("upload:") Then
		lblFilesStatus.Text = Lang.Format("files_sent", Array As String(name))
		adb.ListFolder(filesPath, FILES_TAG)
	End If
End Sub

'"download:video.mp4" -> "video.mp4"
Private Sub TagName (Tag As String) As String
	Dim i As Int = Tag.IndexOf(":")
	If i < 0 Then Return Tag
	Return Tag.SubString(i + 1)
End Sub

'================ Mirror ================

Private Sub BuildMirror (Page As B4XView)
	AddTitle(Page, Tr("mirror_title"))
	Dim w As Int = Page.Width
	Dim h As Int = Page.Height

	lblMirror = NewLabel("", 13, False, Theme.MUTED)
	lblMirror.SetTextAlignment("CENTER", "LEFT")
	Page.AddView(lblMirror, 20dip, 50dip, w - 40dip, 30dip)

	mirrorBox = xui.CreatePanel("")
	Page.AddView(mirrorBox, 16dip, 86dip, w - 32dip, h - 86dip - 16dip)
	mirrorBox.SetColorAndBorder(Theme.SURFACE, 1dip, Theme.BORDER, 20dip)

	Dim iv As ImageView
	iv.Initialize("")
	mirrorImage = iv
	mirrorBox.AddView(mirrorImage, 0, 0, 0, 0)

	mirrorTouch = xui.CreatePanel("MirrorTouch")
	mirrorBox.AddView(mirrorTouch, 0, 0, 0, 0)
	frameWidth = 0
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
	Dim b As Bitmap
	b.Initialize2(stream)
	stream.Close
	Dim bmp As B4XBitmap = b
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

'================ Marquee (scrolling text on the TV) ================

Private Sub BuildMarquee (Page As B4XView)
	mqSettings = MarqueeCommand.LoadSettings
	Dim sv As ScrollView
	sv.Initialize(880dip)
	Page.AddView(sv, 0, 0, Page.Width, Page.Height)
	Dim p As B4XView = sv.Panel
	Dim w As Int = Page.Width
	p.Color = xui.Color_Transparent
	Dim title As B4XView = NewLabel(Tr("marquee_title"), 22, True, Theme.TEXT)
	title.SetTextAlignment("CENTER", "LEFT")
	p.AddView(title, 20dip, 8dip, w - 40dip, 44dip)

	Dim et As EditText
	et.Initialize("MarqueeText")
	et.SingleLine = False
	et.Gravity = Gravity.TOP
	et.Hint = Tr("marquee_placeholder")
	et.HintColor = Theme.MUTED
	et.TextSize = 16
	txtMarquee = et
	txtMarquee.TextColor = Theme.TEXT
	txtMarquee.SetColorAndBorder(Theme.SURFACE, 1dip, Theme.BORDER, 16dip)
	txtMarquee.Text = mqSettings.Text
	p.AddView(txtMarquee, 16dip, 58dip, w - 32dip, 100dip)

	'--- speed and size
	lblSpeed = SettingLabel(p, 170dip, w)
	sbSpeed.Initialize("SpeedBar")
	sbSpeed.Max = MarqueeCommand.MAX_SPEED - MarqueeCommand.MIN_SPEED
	sbSpeed.Value = mqSettings.Speed - MarqueeCommand.MIN_SPEED
	p.AddView(sbSpeed, 8dip, 194dip, w - 16dip, 40dip)
	lblSize = SettingLabel(p, 240dip, w)
	sbSize.Initialize("SizeBar")
	sbSize.Max = MarqueeCommand.MAX_SIZE - MarqueeCommand.MIN_SIZE
	sbSize.Value = mqSettings.SizePercent - MarqueeCommand.MIN_SIZE
	p.AddView(sbSize, 8dip, 264dip, w - 16dip, 40dip)

	'--- colours
	Dim lblFg As B4XView = SettingLabel(p, 312dip, w)
	lblFg.Text = Tr("marquee_text_color")
	Dim textPalette() As Int = MarqueeCommand.TextColors
	fgButtons = ColorRow(p, 338dip, "fg", textPalette)
	Dim lblBg As B4XView = SettingLabel(p, 394dip, w)
	lblBg.Text = Tr("marquee_back_color")
	Dim backPalette() As Int = MarqueeCommand.BackColors
	bgButtons = ColorRow(p, 420dip, "bg", backPalette)

	'--- font ("Aa" written in each font)
	Dim lblFont As B4XView = SettingLabel(p, 482dip, w)
	lblFont.Text = Tr("marquee_font")
	fontButtons = FontRow(p, 508dip, w - 32dip, 46dip)

	'--- direction and repeat
	Dim half As Int = (w - 40dip) / 2
	btnLeft = NewButton(p, 16dip, 562dip, half, 48dip, "mq:left", False).SetCaption(Tr("marquee_left"), 14, True)
	btnRight = NewButton(p, 24dip + half, 562dip, half, 48dip, "mq:right", False).SetCaption(Tr("marquee_right"), 14, True)
	btnRepeat = NewButton(p, 16dip, 618dip, half, 48dip, "mq:repeat", False).SetCaption(Tr("marquee_repeat"), 14, True)
	btnOnce = NewButton(p, 24dip + half, 618dip, half, 48dip, "mq:once", False).SetCaption(Tr("marquee_once"), 14, True)

	'--- play / pause / stop
	Dim third As Int = (w - 48dip) / 3
	Dim play As RemoteButton = NewButton(p, 16dip, 684dip, third, 60dip, "mq:play", False)
	play.SetBackground(Theme.PRIMARY).SetIcon(0xE037, 30).SetTextColor(xui.Color_White)
	NewButton(p, 24dip + third, 684dip, third, 60dip, "mq:pause", False).SetIcon(0xE034, 30)
	NewButton(p, 32dip + 2 * third, 684dip, third, 60dip, "mq:stop", False).SetIcon(0xE047, 30)
	Dim halfRow As Int = (w - 40dip) / 2
	NewButton(p, 16dip, 756dip, halfRow, 44dip, "mq:close", True).SetCaption(Tr("marquee_close"), 13, True).SetTextColor(Theme.MUTED)
	NewButton(p, 24dip + halfRow, 756dip, halfRow, 44dip, "mq:install", True).SetCaption(Tr("marquee_reinstall"), 13, True).SetTextColor(Theme.MUTED)

	lblMarqueeStatus = NewLabel(Tr("marquee_hint"), 12, False, Theme.MUTED)
	p.AddView(lblMarqueeStatus, 16dip, 806dip, w - 32dip, 56dip)
	UpdateMarqueeUI
End Sub

Private Sub FontRow (Parent As B4XView, Top As Int, Width As Int, Height As Int) As List
	Dim result As List
	result.Initialize
	Dim files() As String = MarqueeCommand.FontFiles
	Dim gap As Int = 8dip
	Dim bw As Int = (Width - gap * (files.Length - 1)) / files.Length
	For i = 0 To files.Length - 1
		Dim b As RemoteButton = NewButton(Parent, 16dip + i * (bw + gap), Top, bw, Height, "mq:font:" & i, False)
		b.SetCaption("Aa", 18, True)
		b.Label.Font = MarqueeCommand.LoadFont(i, 20)
		result.Add(b)
	Next
	Return result
End Sub

Private Sub SettingLabel (Parent As B4XView, Top As Int, Width As Int) As B4XView
	Dim l As B4XView = NewLabel("", 13, True, Theme.MUTED)
	l.SetTextAlignment("CENTER", "LEFT")
	Parent.AddView(l, 20dip, Top, Width - 40dip, 24dip)
	Return l
End Sub

'A row of round colour buttons; actions "mq:fg:0", "mq:bg:3"...
Private Sub ColorRow (Parent As B4XView, Top As Int, Kind As String, Palette() As Int) As List
	Dim result As List
	result.Initialize
	For i = 0 To Palette.Length - 1
		Dim b As RemoteButton = NewButton(Parent, 16dip + i * 56dip, Top, 46dip, 46dip, "mq:" & Kind & ":" & i, False)
		b.SetBackground(Palette(i))
		result.Add(b)
	Next
	Return result
End Sub

'Shows the current choices: values, selected colours, direction and repeat.
Private Sub UpdateMarqueeUI
	lblSpeed.Text = Lang.Format("marquee_speed", Array As String(mqSettings.Speed))
	lblSize.Text = Lang.Format("marquee_size", Array As String(mqSettings.SizePercent))
	Dim textPalette() As Int = MarqueeCommand.TextColors
	Dim backPalette() As Int = MarqueeCommand.BackColors
	MarkColors(fgButtons, textPalette, mqSettings.TextColor)
	MarkColors(bgButtons, backPalette, mqSettings.BackColor)
	SetChoice(btnLeft, mqSettings.RightToLeft)
	SetChoice(btnRight, Not(mqSettings.RightToLeft))
	SetChoice(btnRepeat, mqSettings.Repeat)
	SetChoice(btnOnce, Not(mqSettings.Repeat))
	For i = 0 To fontButtons.Size - 1
		Dim fontButton As RemoteButton = fontButtons.Get(i)
		SetChoice(fontButton, i = mqSettings.FontIndex)
	Next
End Sub

Private Sub MarkColors (Buttons As List, Palette() As Int, SelectedColor As Int)
	For i = 0 To Buttons.Size - 1
		Dim b As RemoteButton = Buttons.Get(i)
		If Palette(i) = SelectedColor Then
			'check mark in a colour that contrasts with the swatch
			Dim mark As Int = xui.Color_White
			If Palette(i) = 0xFFFFFFFF Or Palette(i) = 0xFFFFD60A Or Palette(i) = 0xFF64D2FF Or Palette(i) = 0xFF30D158 Then mark = xui.Color_Black
			b.SetIcon(0xE5CA, 24).SetTextColor(mark)
		Else
			b.SetCaption("", 12, False)
		End If
	Next
End Sub

Private Sub SetChoice (Choice As RemoteButton, IsSelected As Boolean)
	If IsSelected Then
		Choice.SetBackground(Theme.ACCENT_SOFT).SetTextColor(Theme.ACCENT)
	Else
		Choice.SetBackground(Theme.SURFACE).SetTextColor(Theme.TEXT)
	End If
End Sub

Private Sub HandleMarqueeAction (Command As String)
	Dim parts() As String = Regex.Split(":", Command)
	Select parts(0)
		Case "play"
			mqSettings.Text = txtMarquee.Text.Trim
			If mqSettings.Text = "" Then
				lblMarqueeStatus.Text = Tr("marquee_empty")
				Return
			End If
			marqueePlaying = True
			SendMarquee("play")
		Case "pause"
			marqueePlaying = False
			SendMarquee("pause")
		Case "stop"
			marqueePlaying = False
			SendMarquee("stop")
		Case "close"
			marqueePlaying = False
			SendMarquee("close")
		Case "install"
			MqLog("manual install requested")
			If EnsureConnected = False Then Return
			marqueePending = ""
			InstallMarquee
		Case "left", "right"
			mqSettings.RightToLeft = (parts(0) = "left")
			SettingsChanged
		Case "repeat", "once"
			mqSettings.Repeat = (parts(0) = "repeat")
			SettingsChanged
		Case "fg"
			Dim textColors() As Int = MarqueeCommand.TextColors
			mqSettings.TextColor = textColors(parts(1))
			SettingsChanged
		Case "bg"
			Dim backColors() As Int = MarqueeCommand.BackColors
			mqSettings.BackColor = backColors(parts(1))
			SettingsChanged
		Case "font"
			mqSettings.FontIndex = MarqueeCommand.CheckFont(parts(1))
			SettingsChanged
	End Select
End Sub

Private Sub SpeedBar_ValueChanged (Value As Int, UserChanged As Boolean)
	If UserChanged = False Then Return
	mqSettings.Speed = Value + MarqueeCommand.MIN_SPEED
	SettingsChanged
End Sub

Private Sub SizeBar_ValueChanged (Value As Int, UserChanged As Boolean)
	If UserChanged = False Then Return
	mqSettings.SizePercent = Value + MarqueeCommand.MIN_SIZE
	SettingsChanged
End Sub

'Saves the choices and, while the text is playing, updates the TV after a short pause
'(so moving a slider does not send dozens of commands).
Private Sub SettingsChanged
	UpdateMarqueeUI
	MarqueeCommand.SaveSettings(mqSettings)
	If marqueePlaying = False Then Return
	marqueeUpdateId = marqueeUpdateId + 1
	Dim myId As Int = marqueeUpdateId
	Sleep(350)
	If myId <> marqueeUpdateId Then Return
	mqSettings.Text = txtMarquee.Text.Trim
	If mqSettings.Text <> "" Then SendMarquee("update")
End Sub

Private Sub SendMarquee (Command As String)
	If EnsureConnected = False Then
		MqLog("not connected, command '" & Command & "' ignored")
		Return
	End If
	MarqueeCommand.SaveSettings(mqSettings)
	marqueePending = Command
	Dim cmd As String = MarqueeCommand.Build(Command, mqSettings)
	MqLog("send '" & Command & "': " & cmd)
	adb.Query(cmd, MarqueeCommand.COMMAND_TAG)
End Sub

'Writes a Marquee line to the B4A Logs (tag [Marquee]).
Private Sub MqLog (Message As String)
	'Log cuts lines longer than 4000 characters, so long outputs go in pieces
	Dim text As String = "[Marquee] " & Message
	Do While text.Length > 3000
		Dim cut As Int = text.LastIndexOf2(CRLF, 3000)
		If cut <= 0 Then cut = 3000
		Log(text.SubString2(0, cut))
		text = text.SubString(cut).Trim
	Loop
	Log(text)
End Sub

'Output of "am start": if the Marquee is not on the TV, install this app there and retry.
'IsRetry = the command was resent after installing (no second install, to avoid a loop).
Private Sub MarqueeResult (Output As String, IsRetry As Boolean)
	MqLog("am start output (retry=" & IsRetry & "):" & CRLF & Output.Trim)
	If MarqueeCommand.NeedsInstall(Output) Then
		If IsRetry Then
			MqLog("the activity is still missing after installing")
			lblMarqueeStatus.Text = Lang.Format("marquee_install_failed", Array As String(Output.Trim))
		Else
			MqLog("Marquee not found on the TV -> installing")
			InstallMarquee
		End If
	Else
		lblMarqueeStatus.Text = Tr("marquee_sent")
	End If
	#If DEBUG
	RunMarqueeDiagnostics 'reads the log of the TV; only while developing
	#End If
End Sub

'Asks the TV whether the Marquee really opened: package, process, activity and the
'last log lines of the app (including its crashes). The result goes to the B4A Logs.
Private Sub RunMarqueeDiagnostics
	Dim pkg As String = MarqueeCommand.PACKAGE_NAME
	Dim sb As StringBuilder
	sb.Initialize
	sb.Append("sleep 2; echo '--- package'; pm path ").Append(pkg)
	sb.Append("; echo '--- process'; ps -A 2>/dev/null | grep ").Append(pkg).Append(" || ps | grep ").Append(pkg)
	sb.Append("; echo '--- activity'; dumpsys activity activities | grep -i marquee | head -n 5")
	sb.Append("; echo '--- animator scale'; settings get global animator_duration_scale")
	sb.Append("; echo '--- on screen'; dumpsys window | grep -E 'mCurrentFocus|mFocusedApp' | head -n 3")
	'only the app's own log (tag B4A), crashes and activity starts
	sb.Append("; echo '--- logcat'; logcat -d -t 1500 -v time B4A:V AndroidRuntime:E ActivityTaskManager:I ActivityManager:W *:S | grep -v -E 'Background execution|installPackageLI' | tail -n 40")
	adb.Query(sb.ToString, MQ_DIAG_TAG)
End Sub

'Installs this same app on the TV (it contains the Marquee screen).
Private Sub InstallMarquee
	#If DEBUG
	'A Debug build needs the IDE to run, so on the TV the Marquee would not open.
	MqLog("WARNING: this is a Debug build; compile in Release before installing on the TV")
	lblMarqueeStatus.Text = Tr("marquee_debug_apk")
	#End If
	Try
		Dim ctxt As JavaObject
		ctxt.InitializeContext
		Dim parts() As String = native.RunMethod("ownApkPaths", Array(ctxt))
		MqLog("installing " & parts.Length & " file(s), " & parts(0))
		#If RELEASE
		lblMarqueeStatus.Text = Lang.Format("marquee_installing", Array As String("0%"))
		#End If
		adb.InstallApks(parts, MarqueeCommand.INSTALL_TAG)
	Catch
		MqLog("install error: " & LastException.Message)
		lblMarqueeStatus.Text = Lang.Format("marquee_install_failed", Array As String(LastException.Message))
	End Try
End Sub

Private Sub MarqueeInstalled (Transfer As AdbTransfer)
	Dim output As String = ""
	If Transfer.Message <> Null Then output = Transfer.Message
	MqLog("install finished, success=" & Transfer.Success & ", output:" & CRLF & output)
	If Transfer.Success = False Or output.ToLowerCase.Contains("failure") Then
		lblMarqueeStatus.Text = Lang.Format("marquee_install_failed", Array As String(output))
		Return
	End If
	lblMarqueeStatus.Text = Tr("marquee_installed")
	If marqueePending <> "" Then
		Dim cmd As String = MarqueeCommand.Build(marqueePending, mqSettings)
		MqLog("resend '" & marqueePending & "': " & cmd)
		adb.Query(cmd, MQ_RETRY_TAG)
	End If
End Sub

'================ Settings and About ================

Private Sub BuildSettings (Page As B4XView)
	Dim p As B4XView = AddScrollPage(Page, Tr("tab_settings"))
	Dim w As Int = Min(Page.Width - 32dip, 460dip)
	Dim left As Int = (Page.Width - w) / 2
	AddLanguageCard(p, left, 16dip, w)
	AddThemeCard(p, left, 172dip, w)
	p.Height = 328dip
End Sub

Private Sub BuildAbout (Page As B4XView)
	Dim p As B4XView = AddScrollPage(Page, Tr("tab_about"))
	Dim w As Int = Min(Page.Width - 32dip, 460dip)
	Dim bottom As Int = AddAboutCards(p, (Page.Width - w) / 2, 16dip, w)
	p.Height = bottom + 16dip
End Sub

'Title with a back button, and below it an area that scrolls. Returns the panel for the content.
Private Sub AddScrollPage (Page As B4XView, Title As String) As B4XView
	NewButton(Page, 4dip, 4dip, 48dip, 48dip, "tab:" & TAB_HOME, True).SetIcon(0xE5C4, 24)
	Page.AddView(NewLeftLabel(Title, 17, True, Theme.TEXT), 60dip, 0, Page.Width - 76dip, 56dip)
	Dim sv As ScrollView
	sv.Initialize(100dip)
	Page.AddView(sv, 0, 56dip, Page.Width, Page.Height - 56dip)
	Dim p As B4XView = sv.Panel
	p.Color = xui.Color_Transparent
	Return p
End Sub

'Card with a title, a hint and the choices side by side.
Private Sub AddChoiceCard (Parent As B4XView, Left As Int, Top As Int, Width As Int, Title As String, Hint As String, Action As String, Codes As List, Names As List, Selected As String)
	Dim c As B4XView = AddInfoCard(Parent, Left, Top, Width, 140dip)
	c.AddView(NewLeftLabel(Title, 16, True, Theme.TEXT), 20dip, 12dip, Width - 40dip, 26dip)
	c.AddView(NewLeftLabel(Hint, 13, False, Theme.MUTED), 20dip, 40dip, Width - 40dip, 24dip)
	Dim box As B4XView = xui.CreatePanel("")
	c.AddView(box, 20dip, 80dip, Width - 40dip, 46dip)
	box.SetColorAndBorder(Theme.SURFACE_SOFT, 1dip, Theme.BORDER, 10dip)
	Dim itemWidth As Int = (Width - 48dip) / Codes.Size
	For i = 0 To Codes.Size - 1
		Dim code As String = Codes.Get(i)
		Dim choice As RemoteButton = NewButton(box, 4dip + i * itemWidth, 4dip, itemWidth, 38dip, Action & ":" & code, True)
		choice.SetRadius(7dip).SetCaption(Names.Get(i), 13, True)
		If code = Selected Then
			choice.SetBackground(Theme.ACCENT_SOFT).SetTextColor(Theme.ACCENT)
		Else
			choice.SetTextColor(Theme.MUTED)
		End If
	Next
End Sub

Private Sub AddLanguageCard (Parent As B4XView, Left As Int, Top As Int, Width As Int)
	AddChoiceCard(Parent, Left, Top, Width, Tr("language"), Tr("language_hint"), "language", _
		Array("auto", "pt", "en"), Array(Tr("theme_auto"), "Português", "English"), Lang.Preference)
End Sub

Private Sub AddThemeCard (Parent As B4XView, Left As Int, Top As Int, Width As Int)
	Dim codes As List = Theme.Choices
	Dim names As List
	names.Initialize
	For Each code As String In codes
		names.Add(Tr("theme_" & code))
	Next
	AddChoiceCard(Parent, Left, Top, Width, Tr("theme"), Tr("theme_hint"), "theme", codes, names, Theme.Preference)
End Sub

'The app and its author, in the same layout as LoteDoc and Quotey. Returns where it ends.
Private Sub AddAboutCards (Parent As B4XView, Left As Int, Top As Int, Width As Int) As Int
	Dim c As B4XView = AddInfoCard(Parent, Left, Top, Width, 84dip + 5 * ABOUT_ROW)
	Dim iv As ImageView
	iv.Initialize("")
	Dim logo As B4XView = iv
	c.AddView(logo, 22dip, 20dip, 44dip, 44dip)
	Try
		logo.SetBitmap(xui.LoadBitmapResize(File.DirAssets, "smarttvremote.png", 44dip, 44dip, True))
	Catch
		Log(LastException) 'the page opens without the picture
	End Try
	c.AddView(NewLeftLabel(Tr("app_title"), 22, False, Theme.TEXT), 82dip, 0, Width - 100dip, 84dip)
	AddAboutRow(c, 0, Lang.Format("about_version", Array As String(AppInfo.VERSION)), AppInfo.SitePage, 0xE89E)
	AddAboutRow(c, 1, Tr("about_portfolio"), AppInfo.PORTFOLIO_URL, 0xE89E)
	AddAboutRow(c, 2, "LinkedIn", AppInfo.LINKEDIN_URL, 0xE89E)
	AddAboutRow(c, 3, Tr("about_privacy"), AppInfo.PrivacyPage, 0xE89E)
	AddAboutRow(c, 4, Tr("about_report"), AppInfo.ReportLink, 0xE0BE)

	Dim noteTop As Int = Top + 84dip + 5 * ABOUT_ROW + 16dip
	Dim n As B4XView = AddInfoCard(Parent, Left, noteTop, Width, NOTE_HEIGHT)
	n.AddView(NewLeftLabel("Smart TV Remote", 14, False, Theme.TEXT), 22dip, 14dip, Width - 44dip, 24dip)
	n.AddView(NewLeftLabel(Lang.Format("about_author", Array As String(AppInfo.AUTHOR, AppInfo.YEAR)) & CRLF & AppInfo.AUTHOR_EMAIL, 14, False, Theme.MUTED), 22dip, 38dip, Width - 44dip, 46dip)
	n.AddView(NewLeftLabel(Tr("about_local"), 14, False, Theme.MUTED), 22dip, 84dip, Width - 44dip, 66dip)
	Dim icons As RemoteButton = NewButton(n, 14dip, 154dip, Width - 28dip, 40dip, "url:" & AppInfo.ICONS_URL, True)
	icons.SetRadius(6dip)
	icons.Base.AddView(NewLeftLabel(Tr("about_icons"), 14, False, Theme.ACCENT), 8dip, 0, Width - 44dip, 40dip)
	Return noteTop + NOTE_HEIGHT
End Sub

'One line of the card, which can be tapped. The first one is the version, with its own icon.
Private Sub AddAboutRow (Card As B4XView, Index As Int, Text As String, Url As String, Icon As Int)
	Dim w As Int = Card.Width
	Dim y As Int = 84dip + Index * ABOUT_ROW
	Dim separator As B4XView = xui.CreatePanel("")
	Card.AddView(separator, 1dip, y, w - 2dip, 1dip)
	separator.Color = Theme.BORDER
	Dim h As Int = ABOUT_ROW - 2dip
	Dim row As RemoteButton = NewButton(Card, 1dip, y + 1dip, w - 2dip, h, "url:" & Url, True)
	Dim textLeft As Int = 21dip
	If Index = 0 Then
		row.Base.AddView(NewIconLabel(0xE86C, 22, Theme.ACCENT), 30dip, 0, 26dip, h)
		textLeft = 81dip
	End If
	'The last line follows the round corners of the card
	If Index = 4 Then row.SetRadius(13dip) Else row.SetRadius(0)
	row.Base.AddView(NewLeftLabel(Text, 14, False, Theme.TEXT), textLeft, 0, w - textLeft - 60dip, h)
	row.Base.AddView(NewIconLabel(Icon, 20, Theme.MUTED), w - 50dip, 0, 32dip, h)
End Sub

Private Sub AddInfoCard (Parent As B4XView, Left As Int, Top As Int, Width As Int, Height As Int) As B4XView
	Dim c As B4XView = xui.CreatePanel("")
	Parent.AddView(c, Left, Top, Width, Height)
	c.SetColorAndBorder(Theme.SURFACE, 1dip, Theme.BORDER, 14dip)
	Return c
End Sub

Private Sub NewLeftLabel (Text As String, Size As Float, Bold As Boolean, Color As Int) As B4XView
	Dim x As B4XView = NewLabel(Text, Size, Bold, Color)
	x.SetTextAlignment("CENTER", "LEFT")
	Return x
End Sub

Private Sub OpenUrl (Url As String)
	Try
		Dim i As Intent
		i.Initialize(i.ACTION_VIEW, Url)
		StartActivity(i)
	Catch
		Log(LastException) 'no browser or email app
	End Try
End Sub

'================ Bottom navigation ================

Private Sub BuildNavigation
	Dim nav As B4XView = AddSurface(Root, 12dip, insetTop + pageHeight + 6dip, Root.Width - 24dip, navHeight - 14dip)
	Dim icons() As Int = Array As Int(0xE88A, 0xE323, 0xE312, 0xE2C7, 0xE307, 0xE048)
	Dim names() As String = Array As String(Tr("tab_home"), Tr("tab_mouse"), Tr("tab_keyboard"), Tr("tab_files"), Tr("tab_mirror"), Tr("tab_marquee"))
	Dim tw As Int = nav.Width / NAV_COUNT
	For i = 0 To NAV_COUNT - 1
		Dim b As RemoteButton = NewButton(nav, i * tw + 3dip, 4dip, tw - 6dip, nav.Height - 8dip, "tab:" & i, True)
		Dim icon As B4XView = NewIconLabel(icons(i), 22, Theme.TEXT)
		b.Base.AddView(icon, 0, 4dip, b.Base.Width, b.Base.Height * 0.55)
		Dim caption As B4XView = NewLabel(names(i), 9, True, Theme.TEXT)
		b.Base.AddView(caption, 0, b.Base.Height * 0.55, b.Base.Width, b.Base.Height * 0.4)
		navButtons(i) = b
		navIcons(i) = icon
		navLabels(i) = caption
	Next
End Sub

Private Sub SelectTab (Index As Int)
	Dim previous As Int = currentTab
	currentTab = Index
	For i = 0 To TAB_COUNT - 1
		pages(i).Visible = (i = Index)
	Next
	For i = 0 To NAV_COUNT - 1
		If i = Index Then
			navButtons(i).SetBackground(Theme.ACCENT_SOFT)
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
	If Index = TAB_FILES And adb.IsConnected And filesLoaded = False Then OpenFolder(filesPath)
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
	card.AddView(lblPicker, S(16), S(74), S(328), S(40))

	pickerRows = xui.CreatePanel("")
	card.AddView(pickerRows, S(16), S(120), S(328), S(360))

	AddKey(card, 16, 486, 328, 52, "picker:scan", False).SetCaption(Tr("scan_again"), 14 * scale, True)

	txtManualIp = NewTextField("", Tr("manual_ip_hint"))
	card.AddView(txtManualIp, S(16), S(552), S(220), S(52))
	AddKey(card, 244, 552, 100, 52, "picker:manual", False).SetBackground(Theme.PRIMARY).SetCaption(Tr("connect"), 14 * scale, True).SetTextColor(xui.Color_White)

	'Settings, About and close
	AddKey(card, 16, 618, 124, 48, "settings", False).SetCaption(Tr("tab_settings"), 13 * scale, True)
	AddKey(card, 148, 618, 100, 48, "about", False).SetCaption(Tr("tab_about"), 13 * scale, True)
	AddKey(card, 256, 618, 88, 48, "picker:close", True).SetCaption(Tr("close"), 13 * scale, True)

	For i = 0 To devices.Size - 1
		AddDeviceRow(devices.Get(i), i)
	Next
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
	Try
		Dim ctxt As JavaObject
		ctxt.InitializeContext
		multicastLock = native.RunMethod("acquireMulticast", Array(ctxt))
	Catch
		Log(LastException) 'mDNS still works partially without the lock
	End Try
	discovery.Scan(adb.DEFAULT_PORT)
End Sub

Private Sub Discovery_DeviceFound (Device As TvDevice)
	If Device.Name = "" Then Device.Name = Tr("default_tv_name")
	devices.Add(Device)
	AddDeviceRow(Device, devices.Size - 1)
End Sub

Private Sub AddDeviceRow (Device As TvDevice, Index As Int)
	If Index >= MAX_ROWS Then Return
	Dim row As RemoteButton = AddKey(pickerRows, 0, Index * 72, 328, 64, "device:" & Index, False)
	Dim supported As Boolean = discovery.HasService(Device, discovery.SERVICE_ADB)
	Dim iconColor As Int = Theme.TEXT
	If supported = False Then iconColor = Theme.MUTED
	row.Base.AddView(NewIconLabel(0xE333, 26 * scale, iconColor), S(8), 0, S(48), row.Base.Height)
	Dim info As B4XView = NewLabel(Device.Name & CRLF & Device.Ip & "  ·  " & ServicesText(Device), 13 * scale, True, iconColor)
	info.SetTextAlignment("CENTER", "LEFT")
	row.Base.AddView(info, S(60), 0, row.Base.Width - S(70), row.Base.Height)
	If Device.Ip = currentTv.Ip Then row.SetBackground(Theme.ACCENT_SOFT)
End Sub

'"ADB · Android TV Remote"
Private Sub ServicesText (Device As TvDevice) As String
	Dim parts As List
	parts.Initialize
	If discovery.HasService(Device, discovery.SERVICE_ADB) Then parts.Add(Tr("svc_adb"))
	If discovery.HasService(Device, discovery.SERVICE_ADB_TLS) Or discovery.HasService(Device, discovery.SERVICE_ADB_PAIRING) Then parts.Add(Tr("svc_adb_tls"))
	If discovery.HasService(Device, discovery.SERVICE_ATV_REMOTE) Then parts.Add(Tr("svc_atv"))
	Dim sb As StringBuilder
	sb.Initialize
	For Each p As String In parts
		If sb.Length > 0 Then sb.Append(" · ")
		sb.Append(p)
	Next
	Return sb.ToString
End Sub

Private Sub Discovery_ScanCompleted (Count As Int)
	Try
		native.RunMethod("releaseMulticast", Array(multicastLock))
	Catch
		Log(LastException)
	End Try
	multicastLock = Null
	Dim adbDevices As List
	adbDevices.Initialize
	For Each d As TvDevice In devices
		If discovery.HasService(d, discovery.SERVICE_ADB) Then adbDevices.Add(d)
	Next
	Select Count
		Case 0
			lblPicker.Text = Tr("no_tv_found")
		Case 1
			lblPicker.Text = Tr("one_tv_found")
		Case Else
			lblPicker.Text = Lang.Format("many_tvs_found", Array As String(Count))
	End Select
	'Only one TV with ADB on the network: connect to it automatically
	If adbDevices.Size = 1 And autoPick And adb.IsConnected = False And isConnecting = False Then Connect(adbDevices.Get(0))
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
		Case "files"
			HandleFilesAction(arg)
		Case "device"
			SelectDevice(devices.Get(arg))
		Case "picker"
			HandlePickerAction(arg)
		Case "about"
			picker.Visible = False
			SelectTab(TAB_ABOUT)
		Case "settings"
			picker.Visible = False
			SelectTab(TAB_SETTINGS)
		Case "mq"
			HandleMarqueeAction(arg)
		Case "url"
			OpenUrl(arg)
		Case "language"
			Lang.SetPreference(arg)
			BuildUI
		Case "theme"
			Theme.SetPreference(arg)
			SystemBars.SetColors(Root, Theme.BACKGROUND, Theme.Dark)
			BuildUI
	End Select
End Sub

Private Sub HandleFilesAction (Command As String)
	Select Command
		Case "up"
			OpenFolder(adb.ParentPath(filesPath))
		Case "refresh"
			OpenFolder(filesPath)
		Case "upload"
			UploadFile
		Case "newfolder"
			NewFolder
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

'Connects if the TV offers ADB; otherwise explains that pairing is needed.
Private Sub SelectDevice (Device As TvDevice)
	If discovery.HasService(Device, discovery.SERVICE_ADB) Then
		Connect(Device)
	Else
		lblPicker.Text = Lang.Format("needs_pairing", Array As String(ServicesText(Device)))
	End If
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
	If Tag = MarqueeCommand.COMMAND_TAG Or Tag = MQ_RETRY_TAG Then
		MarqueeResult(Output, Tag = MQ_RETRY_TAG)
		Return
	End If
	If Tag = MQ_DIAG_TAG Then
		MqLog("TV diagnostics:" & CRLF & Output.Trim)
		Return
	End If
	If Tag = FILEOP_TAG Then
		If Output.Contains(adb.OK_MARK) Then
			lblFilesStatus.Text = Tr("files_done")
		Else
			lblFilesStatus.Text = Lang.Format("files_op_failed", Array As String(Output.Trim))
		End If
		OpenFolder(filesPath)
		Return
	End If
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
	If Code = TvKeys.VOLUME_MUTE Then
		If tvState.Muted = 1 Then tvState.Muted = 0 Else tvState.Muted = 1
	Else If Code = TvKeys.MEDIA_PLAY_PAUSE Then
		If tvState.Playing = 1 Then tvState.Playing = 0 Else tvState.Playing = 1
	Else If Code = TvKeys.VOLUME_UP Or Code = TvKeys.VOLUME_DOWN Then
		tvState.Muted = 0
		If tvState.Volume >= 0 Then
			If Code = TvKeys.VOLUME_UP Then tvState.Volume = tvState.Volume + 1 Else tvState.Volume = Max(0, tvState.Volume - 1)
		End If
	Else If Code = TvKeys.POWER_BUTTON Then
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
	filesLoaded = False
	currentTv = Device
	lblStatus.Text = Lang.Format("connecting_to", Array As String(Device.Name, Device.Ip))
	lblPicker.Text = lblStatus.Text
	UpdateConnectionUI
	adb.Connect(Device.Ip, Device.Port, xui.DefaultFolder)
End Sub

Private Sub Tv_Connected
	isConnecting = False
	TvStore.SaveLast(currentTv)
	lblStatus.Text = Lang.Format("connected_to", Array As String(currentTv.Ip))
	picker.Visible = False
	UpdateConnectionUI
	If currentTab = TAB_MIRROR Then RequestFrame
	If currentTab = TAB_FILES Then OpenFolder(filesPath)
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

'================ Android helpers (Java) ================
#If JAVA
import android.content.ContentValues;
import android.content.Context;
import android.database.Cursor;
import android.net.Uri;
import android.net.wifi.WifiManager;
import android.os.Build;
import android.os.Environment;
import android.provider.MediaStore;
import android.provider.OpenableColumns;
import java.io.File;
import java.io.FileOutputStream;
import java.io.IOException;

// Creates Download/SmartTVRemote/<name> and returns {OutputStream, display path}.
// Android 10+: MediaStore (no permission). Older: app folder on external storage.
public static Object[] openDownload(Context ctx, String name) throws Exception {
	if (Build.VERSION.SDK_INT >= 29) {
		ContentValues v = new ContentValues();
		v.put(MediaStore.MediaColumns.DISPLAY_NAME, name);
		v.put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS + "/SmartTVRemote");
		Uri uri = ctx.getContentResolver().insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, v);
		if (uri == null) throw new IOException("cannot create " + name);
		return new Object[] { ctx.getContentResolver().openOutputStream(uri), "Download/SmartTVRemote/" + name };
	}
	File dir = new File(ctx.getExternalFilesDir(null), "Download");
	dir.mkdirs();
	File f = new File(dir, name);
	return new Object[] { new FileOutputStream(f), f.getAbsolutePath() };
}

// Display name and size of a content:// uri chosen with ContentChooser.
public static Object[] queryNameSize(Context ctx, String uriString) {
	String name = "file";
	long size = -1;
	try {
		Uri uri = Uri.parse(uriString);
		Cursor c = ctx.getContentResolver().query(uri, null, null, null, null);
		if (c != null) {
			try {
				if (c.moveToFirst()) {
					int i = c.getColumnIndex(OpenableColumns.DISPLAY_NAME);
					if (i >= 0) name = c.getString(i);
					int j = c.getColumnIndex(OpenableColumns.SIZE);
					if (j >= 0 && !c.isNull(j)) size = c.getLong(j);
				}
			} finally {
				c.close();
			}
		}
	} catch (Exception e) { }
	return new Object[] { name, size };
}

// Files of this app, to install it on the TV for the Marquee. From Google Play it comes in
// parts, and the main one alone is refused by the TV (missing split).
public static String[] ownApkPaths(Context ctx) {
	android.content.pm.ApplicationInfo info = ctx.getApplicationInfo();
	String[] splits = info.splitSourceDirs;
	int count = splits == null ? 0 : splits.length;
	String[] all = new String[count + 1];
	all[0] = info.sourceDir;
	for (int i = 0; i < count; i++) all[i + 1] = splits[i];
	return all;
}

// Lets the app receive multicast (mDNS) packets while scanning.
public static Object acquireMulticast(Context ctx) {
	WifiManager wm = (WifiManager) ctx.getApplicationContext().getSystemService(Context.WIFI_SERVICE);
	WifiManager.MulticastLock lock = wm.createMulticastLock("smarttvremote");
	lock.setReferenceCounted(false);
	lock.acquire();
	return lock;
}

public static void releaseMulticast(Object lock) {
	if (lock != null) ((WifiManager.MulticastLock) lock).release();
}
#End If
