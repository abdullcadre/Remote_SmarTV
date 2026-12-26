B4J=true
Group=UI
ModulesStructureVersion=1
Type=Class
Version=9.85
@EndOfDesignText@
'DesktopApp - desktop user interface (B4J only).
'Sidebar with the TVs found on the network and four sections:
'  Remote - remote control with keyboard shortcuts and text input
'  Screen - the TV screen inside the app, controlled with mouse and keyboard (like a remote desktop)
'  Marquee - full screen scrolling text on the TV (play / pause / stop)
'  Files  - two panes (computer / TV), transfer with buttons or drag and drop
'  Apps   - list, open, force stop, uninstall and install APKs (drag and drop)
'  Tools  - mirror and control with scrcpy, screenshots and screen recording
'  About  - application and author
'Created by B4XMainPage, which forwards the page events.
'
'Uses: AdbClient, TvDiscovery, TvStateParser, RemoteButton, TvKeys, Theme, Lang, TvStore.
'Libraries: jCore, jFX, B4XPages, JavaObject, jShell.

Sub Class_Globals
	Private mPage As Object
	Private Root As B4XView
	Private xui As XUI
	Private fx As JFX

	Private adb As AdbClient
	Private discovery As TvDiscovery
	Private tvState As TvState
	Private stateTimer As Timer
	Private stateQuerySince As Long
	Private Const STATE_TAG As String = "state"

	Private Const SIDEBAR_WIDTH As Int = 270
	Private Const NAV_HEIGHT As Int = 76

	'Connection
	Private isConnecting As Boolean
	Private currentTv As TvDevice
	Private devices As List

	'Sidebar
	Private sidebar As B4XView
	Private lblTitle, lblConnection, lblDevicesTitle, lblScan As B4XView
	Private connectionDot As B4XView
	Private lvDevices As ListView
	Private btnScan, btnConnect, btnLanguage As RemoteButton
	Private txtIp As B4XView

	'Sections
	Private Const SECTION_REMOTE As Int = 0
	Private Const SECTION_SCREEN As Int = 1
	Private Const SECTION_MARQUEE As Int = 2
	Private Const SECTION_FILES As Int = 3
	Private Const SECTION_APPS As Int = 4
	Private Const SECTION_TOOLS As Int = 5
	Private Const SECTION_ABOUT As Int = 6
	Private Const SECTION_COUNT As Int = 7
	Private currentSection As Int
	Private navBar As B4XView
	Private navButtons(7) As RemoteButton
	Private sections(7) As B4XView

	'Marquee
	Private mqSettings As MarqueeSettings
	Private marqueeForm, marqueeSide, previewBox, previewText As B4XView
	Private txtMarquee As TextArea
	Private sliderSpeed, sliderSize As Slider
	Private lblSpeed, lblSize, lblMarqueeStatus, lblApk As B4XView
	Private fgButtons, bgButtons, fontButtons As List
	Private btnLeft, btnRight, btnRepeat, btnOnce As RemoteButton
	Private marqueePlaying As Boolean
	Private marqueePending As String
	Private marqueeUpdateId As Int
	Private aboutCard As B4XView
	Private Const ABOUT_HEIGHT As Int = 608
	Private Const ABOUT_ROW As Int = 50
	Private Const NOTE_HEIGHT As Int = 114
	Private tvChip As RemoteButton
	Private tvChipDot, tvChipName As B4XView
	Private sidebarOpen As Boolean = True
	Private sideWidth As Int = 270

	'Screen (remote desktop style)
	Private screenToolbar, screenBox, screenImage, screenPad, screenCursor As B4XView
	Private lblScreenStatus As B4XView
	Private screenBusy As Boolean
	Private screenFrameW, screenFrameH As Int
	Private screenDownX, screenDownY As Float
	Private screenDownTime As Long
	Private screenDragged As Boolean
	Private screenLastFrame As Long
	Private screenFps As Float
	Private shotPending As Boolean

	'Remote
	Private remoteCluster, remoteSide As B4XView
	Private lblTvName, lblRemoteStatus, lblShortcuts, lblVolume As B4XView
	Private btnPower, btnMute, btnPlay As RemoteButton
	Private txtSend As B4XView
	Private btnSend As RemoteButton
	Private numPad As B4XView
	Private appsRow As B4XView

	'Files
	Private Const FILES_TAG As String = "files"
	Private pcPath As String
	Private tvPath As String = "/sdcard/"
	Private pcEntries, tvEntries As List 'AdbFileEntry
	Private lblPcTitle, lblTvTitle, lblPcPath, lblTvPath, lblFilesStatus, lblDropHint As B4XView
	Private lvPc, lvTv As ListView
	Private pcToolbar, tvToolbar, filesMiddle As B4XView
	Private filesLoaded As Boolean
	Private pendingUploads As Int

	'Apps
	Private Const APPS_TAG As String = "apps"
	Private Const UNINSTALL_TAG As String = "uninstall"
	Private Const DELETE_TAG As String = "delete"
	Private Const FILEOP_TAG As String = "fileop"
	Private appPackages As List
	Private showSystemApps As Boolean
	Private lvApps As ListView
	Private appsToolbar, appsActions As B4XView
	Private lblAppsStatus As B4XView
	Private btnSystemApps As RemoteButton
	Private appsLoaded As Boolean

	'Tools
	Private mirrorCard, shotCard, recordCard As B4XView
	Private lblScrcpyFolder, lblToolsStatus, lblRecordStatus As B4XView
	Private btnScreenOff, btnOnTop, btnRecord As RemoteButton
	Private shotPreview As B4XView
	Private isRecording As Boolean
	Private Const RECORD_PATH As String = "/sdcard/smarttvremote_record.mp4"
	Private lastShotFolder As String

	'Apps opened by the shortcut buttons
	Private Const PKG_YOUTUBE As String = "com.google.android.youtube.tv"
	Private Const PKG_NETFLIX As String = "com.netflix.ninja"
	Private Const PKG_PRIME As String = "com.amazon.amazonvideo.livingroom"
End Sub

Public Sub Initialize
	devices.Initialize
	pcEntries.Initialize
	tvEntries.Initialize
	appPackages.Initialize
	tvState = TvStateParser.NewState
	currentTv = TvStore.CreateDevice("", "")
	pcPath = GetSystemProperty("user.home", File.DirApp)
	adb.Initialize(Me, "Tv")
	discovery.Initialize(Me, "Discovery")
	stateTimer.Initialize("StateTimer", 3000)
End Sub

'Called from B4XPage_Created.
Public Sub Start (Page As Object, RootView As B4XView)
	mPage = Page
	Root = RootView
	FitWindowToScreen
	BuildUI
	InstallKeyboardShortcuts
	Dim last As TvDevice = TvStore.LoadLast
	If last.Ip <> "" Then Connect(last)
	StartScan
End Sub

'Window size and position adapted to the screen (laptops with small screens).
Private Sub FitWindowToScreen
	Dim f As Form = GetForm
	Dim screenW As Double = fx.PrimaryScreen.MaxX - fx.PrimaryScreen.MinX
	Dim screenH As Double = fx.PrimaryScreen.MaxY - fx.PrimaryScreen.MinY
	f.SetWindowSizeLimits(900, 560, 10000, 10000)
	f.WindowWidth = Min(1200, screenW - 40)
	f.WindowHeight = Min(780, screenH - 40)
	f.WindowLeft = fx.PrimaryScreen.MinX + (screenW - f.WindowWidth) / 2
	f.WindowTop = fx.PrimaryScreen.MinY + (screenH - f.WindowHeight) / 2
End Sub

Public Sub Resize (Width As Int, Height As Int)
	If sidebar.IsInitialized Then Layout(Width, Height)
End Sub

Public Sub Closing
	adb.Close
End Sub

Private Sub BuildUI
	Root.RemoveAllViews
	Theme.Load
	Root.Color = Theme.BACKGROUND
	'the lists are new, empty ones
	filesLoaded = False
	appsLoaded = False
	B4XPages.SetTitle(mPage, Tr("app_title"))
	BuildSidebar
	BuildNavigation
	BuildTvChip
	For i = 0 To SECTION_COUNT - 1
		sections(i) = xui.CreatePanel("")
		Root.AddView(sections(i), SIDEBAR_WIDTH, NAV_HEIGHT, 100, 100)
	Next
	BuildRemote(sections(SECTION_REMOTE))
	BuildScreen(sections(SECTION_SCREEN))
	BuildMarquee(sections(SECTION_MARQUEE))
	BuildFiles(sections(SECTION_FILES))
	BuildApps(sections(SECTION_APPS))
	BuildTools(sections(SECTION_TOOLS))
	BuildAbout(sections(SECTION_ABOUT))
	Layout(Root.Width, Root.Height)
	SelectSection(currentSection)
	UpdateConnectionUI
	UpdateStateIcons
	RenderDevices
End Sub

'Positions every view for the current window size.
Private Sub Layout (Width As Int, Height As Int)
	If sidebarOpen Then sideWidth = SIDEBAR_WIDTH Else sideWidth = 0
	sidebar.Visible = sidebarOpen
	Dim cw As Int = Max(500, Width - sideWidth)
	Dim ch As Int = Max(380, Height - NAV_HEIGHT)
	LayoutSidebar(Height)
	'navigation bar on the left, TV chip on the right
	Dim chipW As Int = 230
	Dim navW As Int = Max(440, Min(cw - 48 - chipW, 1000))
	navBar.SetLayoutAnimated(0, sideWidth + 16, 14, navW, NAV_HEIGHT - 26)
	Dim tw As Int = (navW - 8) / SECTION_COUNT
	For i = 0 To SECTION_COUNT - 1
		navButtons(i).Base.SetLayoutAnimated(0, 4 + i * tw, 4, tw - 6, 42)
		navButtons(i).Label.SetLayoutAnimated(0, 0, 0, tw - 6, 42)
		Dim icon As B4XView = navButtons(i).Base.GetView(1)
		icon.Visible = tw > 130
		If tw > 130 Then navButtons(i).Label.SetLayoutAnimated(0, 22, 0, tw - 28, 42)
	Next
	tvChip.Base.SetLayoutAnimated(0, sideWidth + cw - 16 - chipW, 14, chipW, NAV_HEIGHT - 26)
	tvChipName.SetLayoutAnimated(0, 34, 0, chipW - 44, NAV_HEIGHT - 26)
	For i = 0 To SECTION_COUNT - 1
		sections(i).SetLayoutAnimated(0, sideWidth, NAV_HEIGHT, cw, ch)
	Next
	LayoutRemote(cw, ch)
	LayoutScreen(cw, ch)
	LayoutMarquee(cw, ch)
	LayoutFiles(cw, ch)
	LayoutApps(cw, ch)
	LayoutTools(cw, ch)
	LayoutAbout(cw, ch)
End Sub

'================ UI helpers ================

Private Sub NewButton (Parent As B4XView, Left As Int, Top As Int, Width As Int, Height As Int, Action As String, Flat As Boolean) As RemoteButton
	Dim b As RemoteButton
	b.Initialize(Me, "Key")
	b.Create(Parent, Left, Top, Width, Height, Action, Flat)
	Return b
End Sub

Private Sub NewLabel (Text As String, Size As Float, Bold As Boolean, Color As Int) As B4XView
	Dim l As Label
	l.Initialize("")
	Dim x As B4XView = l
	If Bold Then x.Font = xui.CreateDefaultBoldFont(Size) Else x.Font = xui.CreateDefaultFont(Size)
	x.Text = Text
	x.TextColor = Color
	x.SetTextAlignment("CENTER", "LEFT")
	l.WrapText = True
	Dim jo As JavaObject = l
	jo.RunMethod("setMouseTransparent", Array(True))
	Return x
End Sub

Private Sub SetBounds (View As B4XView, Left As Int, Top As Int, Width As Int, Height As Int)
	View.SetLayoutAnimated(0, Left, Top, Width, Height)
End Sub

Private Sub ViewWidth (View As B4XView) As Int
	Return Max(200, View.Width)
End Sub

Private Sub NewIconLabel (CodePoint As Int, Size As Float, Color As Int) As B4XView
	Dim x As B4XView = NewLabel(Chr(CodePoint), Size, False, Color)
	x.Font = xui.CreateMaterialIcons(Size)
	x.SetTextAlignment("CENTER", "CENTER")
	Return x
End Sub

Private Sub NewTextField (EventName As String, Hint As String) As B4XView
	Dim tf As TextField
	tf.Initialize(EventName)
	tf.PromptText = Hint
	tf.Style = "-fx-background-color: " & Css(Theme.SURFACE) & "; -fx-text-fill: " & Css(Theme.TEXT) & _
		"; -fx-prompt-text-fill: " & Css(Theme.MUTED) & "; -fx-border-color: " & Css(Theme.BORDER) & _
		"; -fx-background-radius: 10; -fx-border-radius: 10; -fx-font-size: 14px;"
	Return tf
End Sub

'Colour for a JavaFX style, e.g. "#DE3A1F".
Private Sub Css (Color As Int) As String
	Return MarqueeCommand.ColorHex(Color)
End Sub

Private Sub NewListView (EventName As String, Multiple As Boolean) As ListView
	Dim lv As ListView
	lv.Initialize(EventName)
	lv.Style = "-fx-background-color: " & Css(Theme.SURFACE) & "; -fx-control-inner-background: " & Css(Theme.SURFACE) & _
		"; -fx-control-inner-background-alt: " & Css(Theme.SURFACE) & "; -fx-selection-bar: " & Css(Theme.ACCENT_SOFT) & _
		"; -fx-selection-bar-non-focused: " & Css(Theme.ACCENT_SOFT) & "; -fx-border-color: " & Css(Theme.BORDER) & _
		"; -fx-background-radius: 12; -fx-border-radius: 12; -fx-padding: 4;"
	If Multiple Then
		Dim jo As JavaObject = lv
		Dim sm As JavaObject = jo.RunMethod("getSelectionModel", Null)
		Dim mode As JavaObject
		mode.InitializeStatic("javafx.scene.control.SelectionMode")
		sm.RunMethod("setSelectionMode", Array(mode.GetField("MULTIPLE")))
	End If
	Return lv
End Sub

'Indexes of the selected rows.
Private Sub SelectedIndexes (lv As ListView) As List
	Dim jo As JavaObject = lv
	Dim sm As JavaObject = jo.RunMethod("getSelectionModel", Null)
	Dim result As List
	result.Initialize
	Dim indexes As List = sm.RunMethod("getSelectedIndices", Null)
	For Each i As Int In indexes
		result.Add(i)
	Next
	Return result
End Sub

'One list row: icon, name and detail.
Private Sub NewRow (Width As Int, Icon As Int, Name As String, Detail As String, Color As Int) As B4XView
	Dim p As B4XView = xui.CreatePanel("")
	p.SetLayoutAnimated(0, 0, 0, Width, 40)
	p.AddView(NewIconLabel(Icon, 20, Color), 0, 0, 36, 40)
	Dim n As B4XView = NewLabel(Name, 14, False, Color)
	p.AddView(n, 40, 0, Width - 180, 40)
	Dim d As B4XView = NewLabel(Detail, 12, False, Theme.MUTED)
	d.SetTextAlignment("CENTER", "RIGHT")
	p.AddView(d, Width - 140, 0, 130, 40)
	Return p
End Sub

Private Sub AddCard (Parent As B4XView) As B4XView
	Dim p As B4XView = xui.CreatePanel("")
	Parent.AddView(p, 0, 0, 100, 100)
	p.SetColorAndBorder(Theme.SURFACE, 1, Theme.BORDER, 16)
	Return p
End Sub

Private Sub AddSurface (Parent As B4XView, Left As Int, Top As Int, Width As Int, Height As Int) As B4XView
	Dim p As B4XView = xui.CreatePanel("")
	Parent.AddView(p, Left, Top, Width, Height)
	p.SetColorAndBorder(Theme.SURFACE, 1, Theme.BORDER, Min(Width, Height) / 2)
	Return p
End Sub

Private Sub Tr (Key As String) As String
	Return Lang.Get(Key)
End Sub

Private Sub KeyAction (Code As Int) As String
	Return "key:" & Code
End Sub

Private Sub FormatSize (Bytes As Long) As String
	If Bytes < 1024 Then Return Bytes & " B"
	If Bytes < 1024 * 1024 Then Return NumberFormat2(Bytes / 1024, 1, 1, 0, False) & " KB"
	If Bytes < 1024 * 1024 * 1024 Then Return NumberFormat2(Bytes / 1024 / 1024, 1, 1, 0, False) & " MB"
	Return NumberFormat2(Bytes / 1024 / 1024 / 1024, 1, 2, 0, False) & " GB"
End Sub

Private Sub GetForm As Form
	Return B4XPages.GetNativeParent(mPage)
End Sub

Private Sub IsWindows As Boolean
	Return GetSystemProperty("os.name", "").ToLowerCase.Contains("win")
End Sub

'"20261207_063400"
Private Sub Timestamp As String
	Dim t As Long = DateTime.Now
	Return DateTime.GetYear(t) & NumberFormat(DateTime.GetMonth(t), 2, 0) & NumberFormat(DateTime.GetDayOfMonth(t), 2, 0) & "_" & _
		NumberFormat(DateTime.GetHour(t), 2, 0) & NumberFormat(DateTime.GetMinute(t), 2, 0) & NumberFormat(DateTime.GetSecond(t), 2, 0)
End Sub

'User folder such as Pictures or Videos, with a SmartTVRemote sub folder.
Private Sub OutputFolder (Kind As String) As String
	Dim base As String = File.Combine(GetSystemProperty("user.home", File.DirApp), Kind)
	If File.Exists(base, "") = False Then base = GetSystemProperty("user.home", File.DirApp)
	File.MakeDir(base, "SmartTVRemote")
	Return File.Combine(base, "SmartTVRemote")
End Sub

'================ Sidebar ================

Private Sub BuildSidebar
	sidebar = xui.CreatePanel("")
	Root.AddView(sidebar, 0, 0, SIDEBAR_WIDTH, 100)
	sidebar.Color = Theme.SURFACE_DARK

	lblTitle = NewLabel(Tr("app_title"), 20, True, Theme.TEXT)
	sidebar.AddView(lblTitle, 18, 14, SIDEBAR_WIDTH - 36, 34)
	connectionDot = xui.CreatePanel("")
	sidebar.AddView(connectionDot, 18, 58, 10, 10)
	lblConnection = NewLabel("", 13, False, Theme.MUTED)
	sidebar.AddView(lblConnection, 36, 48, SIDEBAR_WIDTH - 54, 30)

	lblDevicesTitle = NewLabel(Tr("devices_title").ToUpperCase, 11, True, Theme.MUTED)
	sidebar.AddView(lblDevicesTitle, 18, 92, SIDEBAR_WIDTH - 36, 20)
	lvDevices = NewListView("lvDevices", False)
	sidebar.AddView(lvDevices, 12, 116, SIDEBAR_WIDTH - 24, 100)
	lblScan = NewLabel("", 12, False, Theme.MUTED)
	sidebar.AddView(lblScan, 18, 0, SIDEBAR_WIDTH - 36, 44)

	btnScan = NewButton(sidebar, 12, 0, SIDEBAR_WIDTH - 24, 40, "scan", False).SetCaption(Tr("scan_again"), 13, True)
	txtIp = NewTextField("txtIp", Tr("manual_ip_hint"))
	sidebar.AddView(txtIp, 12, 0, SIDEBAR_WIDTH - 120, 40)
	btnConnect = NewButton(sidebar, SIDEBAR_WIDTH - 100, 0, 88, 40, "manual", False)
	btnConnect.SetBackground(Theme.PRIMARY).SetCaption(Tr("connect"), 13, True).SetTextColor(xui.Color_White)
	btnLanguage = NewButton(sidebar, 12, 0, SIDEBAR_WIDTH - 24, 40, "language", True)
	btnLanguage.SetCaption(Tr("language") & ": " & Lang.LanguageName(Lang.Preference), 12, False).SetTextColor(Theme.MUTED)
End Sub

Private Sub LayoutSidebar (Height As Int)
	sidebar.SetLayoutAnimated(0, 0, 0, SIDEBAR_WIDTH, Height)
	Dim bottom As Int = Height - 16
	btnLanguage.Base.SetLayoutAnimated(0, 12, bottom - 36, SIDEBAR_WIDTH - 24, 36)
	txtIp.SetLayoutAnimated(0, 12, bottom - 88, SIDEBAR_WIDTH - 120, 40)
	btnConnect.Base.SetLayoutAnimated(0, SIDEBAR_WIDTH - 100, bottom - 88, 88, 40)
	btnScan.Base.SetLayoutAnimated(0, 12, bottom - 138, SIDEBAR_WIDTH - 24, 40)
	lblScan.SetLayoutAnimated(0, 18, bottom - 190, SIDEBAR_WIDTH - 36, 46)
	SetBounds(lvDevices, 12, 116, SIDEBAR_WIDTH - 24, Max(80, bottom - 196 - 116))
	RenderDevices
End Sub

Private Sub RenderDevices
	If lvDevices.IsInitialized = False Then Return
	lvDevices.Items.Clear
	Dim w As Int = SIDEBAR_WIDTH - 50
	For Each d As TvDevice In devices
		Dim supported As Boolean = discovery.HasService(d, discovery.SERVICE_ADB)
		Dim color As Int = Theme.TEXT
		If supported = False Then color = Theme.MUTED
		Dim p As B4XView = xui.CreatePanel("")
		p.SetLayoutAnimated(0, 0, 0, w, 52)
		Dim iconColor As Int = color
		If d.Ip = currentTv.Ip And adb.IsConnected Then iconColor = Theme.GREEN
		p.AddView(NewIconLabel(0xE333, 22, iconColor), 0, 0, 34, 52)
		p.AddView(NewLabel(d.Name, 14, True, color), 40, 4, w - 44, 24)
		p.AddView(NewLabel(d.Ip & "  ·  " & ServicesText(d), 11, False, Theme.MUTED), 40, 26, w - 44, 22)
		lvDevices.Items.Add(p)
	Next
End Sub

Private Sub lvDevices_SelectedIndexChanged (Index As Int)
	If Index < 0 Or Index >= devices.Size Then Return
	SelectDevice(devices.Get(Index))
End Sub

Private Sub txtIp_Action
	ConnectManual
End Sub

Private Sub ConnectManual
	Dim ip As String = txtIp.Text.Trim
	If ip = "" Then
		lblScan.Text = Tr("enter_ip")
	Else
		Connect(TvStore.CreateDevice(ip, Lang.Format("tv_with_ip", Array As String(ip))))
	End If
End Sub

Private Sub ServicesText (Device As TvDevice) As String
	Dim sb As StringBuilder
	sb.Initialize
	If discovery.HasService(Device, discovery.SERVICE_ADB) Then sb.Append(Tr("svc_adb"))
	If discovery.HasService(Device, discovery.SERVICE_ADB_TLS) Or discovery.HasService(Device, discovery.SERVICE_ADB_PAIRING) Then
		If sb.Length > 0 Then sb.Append(" · ")
		sb.Append(Tr("svc_adb_tls"))
	End If
	If discovery.HasService(Device, discovery.SERVICE_ATV_REMOTE) Then
		If sb.Length > 0 Then sb.Append(" · ")
		sb.Append(Tr("svc_atv"))
	End If
	Return sb.ToString
End Sub

Private Sub StartScan
	If discovery.IsScanning Then Return
	devices.Clear
	RenderDevices
	lblScan.Text = Tr("scanning")
	discovery.Scan(adb.DEFAULT_PORT)
End Sub

Private Sub Discovery_DeviceFound (Device As TvDevice)
	If Device.Name = "" Then Device.Name = Tr("default_tv_name")
	devices.Add(Device)
	RenderDevices
End Sub

Private Sub Discovery_ScanCompleted (Count As Int)
	Select Count
		Case 0
			lblScan.Text = Tr("no_tv_found")
		Case 1
			lblScan.Text = Tr("one_tv_found")
		Case Else
			lblScan.Text = Lang.Format("many_tvs_found", Array As String(Count))
	End Select
	'Connect automatically when nothing is connected and there is exactly one TV with ADB
	If adb.IsConnected Or isConnecting Then Return
	Dim adbDevices As List
	adbDevices.Initialize
	For Each d As TvDevice In devices
		If discovery.HasService(d, discovery.SERVICE_ADB) Then adbDevices.Add(d)
	Next
	If adbDevices.Size = 1 Then Connect(adbDevices.Get(0))
End Sub

Private Sub SelectDevice (Device As TvDevice)
	If discovery.HasService(Device, discovery.SERVICE_ADB) Then
		Connect(Device)
	Else
		lblScan.Text = Lang.Format("needs_pairing", Array As String(ServicesText(Device)))
	End If
End Sub

Private Sub UpdateConnectionUI
	If tvChip.IsInitialized Then
		Dim chipColor As Int = Theme.MUTED
		If adb.IsConnected Then
			chipColor = Theme.GREEN
		Else If isConnecting Then
			chipColor = Theme.YELLOW
		End If
		tvChipDot.SetColorAndBorder(chipColor, 0, 0, 5)
		If adb.IsConnected Then
			tvChipName.Text = currentTv.Name
		Else If isConnecting Then
			tvChipName.Text = Tr("connecting")
		Else
			tvChipName.Text = Tr("choose_tv")
		End If
	End If
	If adb.IsConnected Then
		connectionDot.SetColorAndBorder(Theme.GREEN, 0, 0, 5)
		lblConnection.Text = Lang.Format("connected_to", Array As String(currentTv.Name))
		lblTvName.Text = currentTv.Name
	Else If isConnecting Then
		connectionDot.SetColorAndBorder(Theme.YELLOW, 0, 0, 5)
		lblConnection.Text = Tr("connecting")
		lblTvName.Text = Tr("connecting")
	Else
		connectionDot.SetColorAndBorder(Theme.MUTED, 0, 0, 5)
		lblConnection.Text = Tr("not_connected")
		lblTvName.Text = Tr("choose_tv")
	End If
End Sub

'================ Navigation ================

Private Sub BuildNavigation
	navBar = xui.CreatePanel("")
	Root.AddView(navBar, SIDEBAR_WIDTH + 16, 14, 600, 50)
	navBar.SetColorAndBorder(Theme.SURFACE, 1, Theme.BORDER, 25)
	Dim icons() As Int = Array As Int(0xE333, 0xE30A, 0xE048, 0xE2C7, 0xE5C3, 0xE869, 0xE88E)
	Dim names() As String = Array As String(Tr("tab_home"), Tr("tab_screen"), Tr("tab_marquee"), Tr("tab_files"), Tr("tab_apps"), Tr("tab_tools"), Tr("tab_about"))
	For i = 0 To SECTION_COUNT - 1
		Dim b As RemoteButton = NewButton(navBar, 4 + i * 158, 4, 150, 42, "section:" & i, True)
		b.SetCaption(names(i), 14, True)
		Dim ic As B4XView = NewIconLabel(icons(i), 20, Theme.TEXT)
		b.Base.AddView(ic, 12, 0, 26, 42)
		navButtons(i) = b
	Next
End Sub

'Button with the connected TV: shows / hides the sidebar with the TVs.
Private Sub BuildTvChip
	tvChip = NewButton(Root, 0, 14, 230, 50, "sidebar", False)
	tvChipDot = xui.CreatePanel("")
	tvChip.Base.AddView(tvChipDot, 16, 20, 10, 10)
	tvChipName = NewLabel("", 13, True, Theme.TEXT)
	tvChip.Base.AddView(tvChipName, 34, 0, 186, 50)
End Sub

Private Sub SetSidebarOpen (Open As Boolean)
	If sidebarOpen = Open Then Return
	sidebarOpen = Open
	Layout(Root.Width, Root.Height)
End Sub

Private Sub SelectSection (Index As Int)
	Dim previous As Int = currentSection
	currentSection = Index
	For i = 0 To SECTION_COUNT - 1
		sections(i).Visible = (i = Index)
		If i = Index Then
			navButtons(i).SetBackground(Theme.ACCENT_SOFT).SetTextColor(Theme.ACCENT)
			navButtons(i).Base.GetView(1).TextColor = Theme.ACCENT
		Else
			navButtons(i).SetBackground(xui.Color_Transparent).SetTextColor(Theme.TEXT)
			navButtons(i).Base.GetView(1).TextColor = Theme.TEXT
		End If
	Next
	If Index = SECTION_FILES And filesLoaded = False Then
		RenderPc
		If adb.IsConnected Then OpenTvFolder(tvPath)
	End If
	If Index = SECTION_APPS And appsLoaded = False And adb.IsConnected Then RefreshApps
	If Index = SECTION_SCREEN And previous <> SECTION_SCREEN Then
		screenBusy = False
		If adb.IsConnected Then lblScreenStatus.Text = Tr("mirror_loading") Else lblScreenStatus.Text = Tr("mirror_connect_first")
		RequestScreenFrame
	End If
End Sub

'================ Remote ================

Private Sub BuildRemote (Page As B4XView)
	remoteCluster = xui.CreatePanel("")
	Page.AddView(remoteCluster, 24, 8, 360, 520)
	Dim p As B4XView = remoteCluster
	Dim icon As Float = 24

	btnPower = NewButton(p, 16, 0, 56, 56, KeyAction(TvKeys.POWER_BUTTON), False).SetIcon(0xE8AC, icon)
	lblTvName = NewLabel("", 15, True, Theme.TEXT)
	lblTvName.SetTextAlignment("CENTER", "CENTER")
	p.AddView(lblTvName, 84, 0, 192, 56)
	btnMute = NewButton(p, 288, 0, 56, 56, KeyAction(TvKeys.VOLUME_MUTE), False).SetIcon(0xE050, icon)

	CornerKey(p, 16, 84, "SETUP", TvKeys.SETTINGS)
	CornerKey(p, 284, 84, "SOURCE", TvKeys.TV_INPUT)
	CornerKey(p, 16, 244, "EXIT", TvKeys.ESCAPE)
	CornerKey(p, 284, 244, "CH-LIST", TvKeys.GUIDE)

	Dim ring As B4XView = AddSurface(p, 65, 76, 230, 230)
	NewButton(ring, 80, 4, 70, 66, KeyAction(TvKeys.DPAD_UP), True).SetIcon(0xE316, icon)
	NewButton(ring, 80, 160, 70, 66, KeyAction(TvKeys.DPAD_DOWN), True).SetIcon(0xE313, icon)
	NewButton(ring, 4, 80, 66, 70, KeyAction(TvKeys.DPAD_LEFT), True).SetIcon(0xE314, icon)
	NewButton(ring, 160, 80, 66, 70, KeyAction(TvKeys.DPAD_RIGHT), True).SetIcon(0xE315, icon)
	NewButton(ring, 67, 67, 96, 96, KeyAction(TvKeys.DPAD_CENTER), False).SetCaption("OK", 20, True).SetBackground(Theme.SURFACE_DARK)

	Dim vol As B4XView = AddSurface(p, 40, 326, 64, 170)
	NewButton(vol, 0, 0, 64, 60, KeyAction(TvKeys.VOLUME_UP), True).SetIcon(0xE145, icon)
	lblVolume = NewLabel(Tr("vol"), 12, True, Theme.MUTED)
	lblVolume.SetTextAlignment("CENTER", "CENTER")
	vol.AddView(lblVolume, 0, 60, 64, 50)
	NewButton(vol, 0, 110, 64, 60, KeyAction(TvKeys.VOLUME_DOWN), True).SetIcon(0xE15B, icon)

	NewButton(p, 118, 326, 56, 56, KeyAction(TvKeys.HOME), False).SetIcon(0xE88A, icon)
	btnPlay = NewButton(p, 186, 326, 56, 56, KeyAction(TvKeys.MEDIA_PLAY_PAUSE), False).SetIcon(0xE037, icon)
	NewButton(p, 118, 416, 124, 70, KeyAction(TvKeys.BACK), False).SetIcon(0xE166, icon)

	Dim chRocker As B4XView = AddSurface(p, 256, 326, 64, 170)
	NewButton(chRocker, 0, 0, 64, 60, KeyAction(TvKeys.CHANNEL_UP), True).SetIcon(0xE316, icon)
	Dim lc As B4XView = NewLabel(Tr("ch"), 12, True, Theme.MUTED)
	lc.SetTextAlignment("CENTER", "CENTER")
	chRocker.AddView(lc, 0, 60, 64, 50)
	NewButton(chRocker, 0, 110, 64, 60, KeyAction(TvKeys.CHANNEL_DOWN), True).SetIcon(0xE313, icon)

	'--- Right side: text, numbers, apps, shortcuts
	remoteSide = xui.CreatePanel("")
	Page.AddView(remoteSide, 420, 8, 400, 520)
	Dim s As B4XView = remoteSide
	s.AddView(NewLabel(Tr("send_text"), 15, True, Theme.TEXT), 0, 0, 400, 30)
	txtSend = NewTextField("txtSend", Tr("keyboard_placeholder"))
	s.AddView(txtSend, 0, 36, 300, 42)
	btnSend = NewButton(s, 312, 36, 88, 42, "send", False)
	btnSend.SetBackground(Theme.PRIMARY).SetCaption(Tr("send"), 13, True).SetTextColor(xui.Color_White)

	numPad = xui.CreatePanel("")
	s.AddView(numPad, 0, 100, 260, 230)
	Dim labels() As String = Array As String("1", "2", "3", "4", "5", "6", "7", "8", "9", "DEL", "0", "OK")
	Dim codes() As Int = Array As Int(TvKeys.Digit(1), TvKeys.Digit(2), TvKeys.Digit(3), _
		TvKeys.Digit(4), TvKeys.Digit(5), TvKeys.Digit(6), TvKeys.Digit(7), TvKeys.Digit(8), _
		TvKeys.Digit(9), TvKeys.DEL, TvKeys.Digit(0), TvKeys.DPAD_CENTER)
	For i = 0 To 11
		NewButton(numPad, (i Mod 3) * 86, Floor(i / 3) * 56, 78, 48, KeyAction(codes(i)), False).SetCaption(labels(i), 16, True)
	Next

	appsRow = xui.CreatePanel("")
	s.AddView(appsRow, 0, 344, 400, 50)
	NewButton(appsRow, 0, 0, 120, 46, "app:" & PKG_YOUTUBE, False).SetCaption("YouTube", 14, True).SetTextColor(Theme.YOUTUBE)
	NewButton(appsRow, 130, 0, 120, 46, "app:" & PKG_NETFLIX, False).SetCaption("NETFLIX", 15, True).SetTextColor(Theme.NETFLIX)
	NewButton(appsRow, 260, 0, 120, 46, "app:" & PKG_PRIME, False).SetCaption("prime video", 14, True).SetTextColor(Theme.PRIME_VIDEO)

	lblShortcuts = NewLabel(Tr("shortcuts"), 12, False, Theme.MUTED)
	s.AddView(lblShortcuts, 0, 410, 400, 60)
	lblRemoteStatus = NewLabel("", 12, False, Theme.MUTED)
	s.AddView(lblRemoteStatus, 0, 476, 400, 30)
End Sub

Private Sub CornerKey (Parent As B4XView, Left As Int, Top As Int, Text As String, Code As Int)
	NewButton(Parent, Left, Top, 60, 60, KeyAction(Code), False).SetCaption(Text, 10, True)
End Sub

'The remote is designed at 800 x 520; it is scaled down when the window is smaller.
Private Sub LayoutRemote (Width As Int, Height As Int)
	Dim s As Float = Min(1, Min((Height - 16) / 520, (Width - 32) / 800))
	Dim x0 As Float = (Width - 800 * s) / 2
	Dim centerY As Float = Height / 2
	remoteCluster.SetLayoutAnimated(0, x0 + 180 * s - 180, centerY - 260, 360, 520)
	remoteSide.SetLayoutAnimated(0, x0 + 600 * s - 200, centerY - 260, 400, 520)
	SetScale(remoteCluster, s)
	SetScale(remoteSide, s)
End Sub

'Scales a view around its centre (JavaFX transform).
Private Sub SetScale (View As B4XView, Factor As Float)
	Dim jo As JavaObject = View
	jo.RunMethod("setScaleX", Array(Factor * 1.0))
	jo.RunMethod("setScaleY", Array(Factor * 1.0))
End Sub

Private Sub txtSend_Action
	SendText
End Sub

Private Sub SendText
	If EnsureConnected = False Then Return
	adb.TypeText(txtSend.Text)
	txtSend.Text = ""
End Sub

'Arrow keys, Enter, Esc... control the TV while the Remote section is shown.
Private Sub InstallKeyboardShortcuts
	Dim rootPane As JavaObject = GetForm.RootPane
	Dim scene As JavaObject = rootPane.RunMethod("getScene", Null)
	Dim handler As Object = scene.CreateEventFromUI("javafx.event.EventHandler", "SceneKey", Null)
	Dim keyEvent As JavaObject
	keyEvent.InitializeStatic("javafx.scene.input.KeyEvent")
	scene.RunMethod("addEventFilter", Array(keyEvent.GetField("KEY_PRESSED"), handler))
	Dim typed As Object = scene.CreateEventFromUI("javafx.event.EventHandler", "SceneTyped", Null)
	scene.RunMethod("addEventFilter", Array(keyEvent.GetField("KEY_TYPED"), typed))
End Sub

'Screen section: printable characters are typed on the TV.
Private Sub SceneTyped_Event (MethodName As String, Args() As Object) As Object
	If currentSection <> SECTION_SCREEN Or adb.IsConnected = False Or FocusInTextField Then Return Null
	Dim ev As JavaObject = Args(0)
	Dim ch As String = ev.RunMethod("getCharacter", Null)
	If ch.Length = 1 And Asc(ch) >= 32 And Asc(ch) <> 127 Then
		adb.TypeText(ch)
		ev.RunMethod("consume", Null)
	End If
	Return Null
End Sub

Private Sub FocusInTextField As Boolean
	Dim rootPane As JavaObject = GetForm.RootPane
	Dim scene As JavaObject = rootPane.RunMethod("getScene", Null)
	Dim owner As Object = scene.RunMethod("getFocusOwner", Null)
	If owner = Null Then Return False
	Dim ownerType As String = GetType(owner)
	Return ownerType.Contains("TextField") Or ownerType.Contains("TextArea")
End Sub

Private Sub SceneKey_Event (MethodName As String, Args() As Object) As Object
	If adb.IsConnected = False Or FocusInTextField Then Return Null
	If currentSection <> SECTION_REMOTE And currentSection <> SECTION_SCREEN Then Return Null
	Dim ev As JavaObject = Args(0)
	Dim codeObj As JavaObject = ev.RunMethod("getCode", Null)
	Dim key As String = codeObj.RunMethod("toString", Null)
	Dim tvKey As Int = -1
	If currentSection = SECTION_SCREEN Then
		'Screen: like a keyboard (letters are typed by SceneTyped)
		Select key
			Case "UP"
				tvKey = TvKeys.DPAD_UP
			Case "DOWN"
				tvKey = TvKeys.DPAD_DOWN
			Case "LEFT"
				tvKey = TvKeys.DPAD_LEFT
			Case "RIGHT"
				tvKey = TvKeys.DPAD_RIGHT
			Case "ENTER"
				tvKey = TvKeys.ENTER
			Case "BACK_SPACE"
				tvKey = TvKeys.DEL
			Case "ESCAPE"
				tvKey = TvKeys.BACK
			Case "HOME"
				tvKey = TvKeys.HOME
		End Select
		If tvKey >= 0 Then
			adb.SendKey(tvKey)
			ev.RunMethod("consume", Null)
		End If
		Return Null
	End If
	Select key
		Case "UP"
			tvKey = TvKeys.DPAD_UP
		Case "DOWN"
			tvKey = TvKeys.DPAD_DOWN
		Case "LEFT"
			tvKey = TvKeys.DPAD_LEFT
		Case "RIGHT"
			tvKey = TvKeys.DPAD_RIGHT
		Case "ENTER"
			tvKey = TvKeys.DPAD_CENTER
		Case "ESCAPE", "BACK_SPACE"
			tvKey = TvKeys.BACK
		Case "HOME"
			tvKey = TvKeys.HOME
		Case "ADD", "PLUS", "EQUALS", "PAGE_UP"
			tvKey = TvKeys.VOLUME_UP
		Case "SUBTRACT", "MINUS", "PAGE_DOWN"
			tvKey = TvKeys.VOLUME_DOWN
		Case "M"
			tvKey = TvKeys.VOLUME_MUTE
		Case "SPACE"
			tvKey = TvKeys.MEDIA_PLAY_PAUSE
	End Select
	If tvKey >= 0 Then
		adb.SendKey(tvKey)
		AfterKey(tvKey)
		ev.RunMethod("consume", Null)
	End If
	Return Null
End Sub

'================ Screen (remote desktop style) ================

Private Sub BuildScreen (Page As B4XView)
	screenToolbar = xui.CreatePanel("")
	Page.AddView(screenToolbar, 16, 0, 600, 44)
	Dim x As Int = 0
	Dim keys() As Int = Array As Int(TvKeys.BACK, TvKeys.HOME, TvKeys.MENU, TvKeys.VOLUME_DOWN, TvKeys.VOLUME_UP, TvKeys.VOLUME_MUTE, TvKeys.POWER_BUTTON)
	Dim icons() As Int = Array As Int(0xE166, 0xE88A, 0xE5D2, 0xE04D, 0xE050, 0xE04F, 0xE8AC)
	For i = 0 To keys.Length - 1
		NewButton(screenToolbar, x, 2, 44, 40, KeyAction(keys(i)), False).SetIcon(icons(i), 20)
		x = x + 50
	Next
	lblScreenStatus = NewLabel("", 12, False, Theme.MUTED)
	screenToolbar.AddView(lblScreenStatus, x + 10, 0, 300, 44)
	Dim smooth As RemoteButton = NewButton(screenToolbar, 0, 2, 190, 40, "screen:scrcpy", False)
	smooth.SetCaption(Tr("screen_smooth"), 13, True)

	screenBox = AddCard(Page)
	screenBox.SetColorAndBorder(Theme.SURFACE_DARK, 1, Theme.BORDER, 16)

	Dim iv As ImageView
	iv.Initialize("")
	iv.PreserveRatio = True
	screenImage = iv
	screenBox.AddView(screenImage, 0, 0, 10, 10)

	'Transparent pane over the image that receives the mouse
	screenPad = xui.CreatePanel("")
	screenBox.AddView(screenPad, 0, 0, 10, 10)
	screenCursor = xui.CreatePanel("")
	screenPad.AddView(screenCursor, 0, 0, 28, 28)
	screenCursor.SetColorAndBorder(Theme.RIPPLE, 2, Theme.ACCENT, 14)
	screenCursor.Visible = False
	Dim jo As JavaObject = screenPad
	Dim handler As Object = jo.CreateEventFromUI("javafx.event.EventHandler", "ScreenMouse", Null)
	jo.RunMethod("setOnMousePressed", Array(handler))
	jo.RunMethod("setOnMouseReleased", Array(handler))
	jo.RunMethod("setOnMouseDragged", Array(handler))
	jo.RunMethod("setOnScroll", Array(handler))
	Dim cursorType As JavaObject
	cursorType.InitializeStatic("javafx.scene.Cursor")
	jo.RunMethod("setCursor", Array(cursorType.GetField("HAND")))
End Sub

Private Sub LayoutScreen (Width As Int, Height As Int)
	screenToolbar.SetLayoutAnimated(0, 16, 0, Width - 32, 44)
	Dim smooth As B4XView = screenToolbar.GetView(screenToolbar.NumberOfViews - 1)
	smooth.SetLayoutAnimated(0, Width - 32 - 190, 2, 190, 40)
	lblScreenStatus.SetLayoutAnimated(0, 7 * 50 + 10, 0, Max(100, Width - 32 - 190 - 7 * 50 - 20), 44)
	screenBox.SetLayoutAnimated(0, 16, 52, Width - 32, Height - 52 - 12)
	FitScreenImage
End Sub

'Centres the image in the box keeping the TV aspect ratio.
Private Sub FitScreenImage
	Dim bw As Int = screenBox.Width - 16
	Dim bh As Int = screenBox.Height - 16
	Dim fw As Int = screenFrameW
	Dim fh As Int = screenFrameH
	If fw = 0 Then
		fw = 16
		fh = 9
	End If
	Dim r As Float = Min(bw / fw, bh / fh)
	Dim iw As Int = fw * r
	Dim ih As Int = fh * r
	Dim il As Int = (screenBox.Width - iw) / 2
	Dim it As Int = (screenBox.Height - ih) / 2
	screenImage.SetLayoutAnimated(0, il, it, iw, ih)
	screenPad.SetLayoutAnimated(0, il, it, iw, ih)
End Sub

Private Sub RequestScreenFrame
	If screenBusy Or adb.IsConnected = False Or currentSection <> SECTION_SCREEN Then Return
	screenBusy = True
	adb.CaptureScreen
End Sub

Private Sub ShowScreenFrame (Png() As Byte)
	Try
		Dim stream As InputStream
		stream.InitializeFromBytesArray(Png, 0, Png.Length)
		Dim img As Image
		img.Initialize2(stream)
		stream.Close
		Dim sizeChanged As Boolean = img.Width <> screenFrameW Or img.Height <> screenFrameH
		screenFrameW = img.Width
		screenFrameH = img.Height
		If sizeChanged Then FitScreenImage
		screenImage.SetBitmap(img)
		Dim now As Long = DateTime.Now
		If screenLastFrame > 0 Then screenFps = 0.7 * screenFps + 0.3 * (1000 / Max(1, now - screenLastFrame))
		screenLastFrame = now
		lblScreenStatus.Text = Lang.Format("screen_fps", Array As String(NumberFormat2(screenFps, 1, 1, 1, False))) & "   " & Tr("screen_hint")
	Catch
		Log(LastException)
		lblScreenStatus.Text = Tr("mirror_error")
	End Try
	Sleep(30)
	RequestScreenFrame
End Sub

'Mouse on the TV image: click = tap, drag = swipe, long press = long tap,
'right click = Back, wheel = scroll.
Private Sub ScreenMouse_Event (MethodName As String, Args() As Object) As Object
	If adb.IsConnected = False Or screenFrameW = 0 Then Return Null
	Dim ev As JavaObject = Args(0)
	Dim kind As String = ev.RunMethodJO("getEventType", Null).RunMethod("getName", Null)
	Dim x As Double = ev.RunMethod("getX", Null)
	Dim y As Double = ev.RunMethod("getY", Null)
	Dim k As Float = screenFrameW / Max(1, screenPad.Width)
	Select kind
		Case "MOUSE_PRESSED"
			Dim button As String = ev.RunMethodJO("getButton", Null).RunMethod("toString", Null)
			If button = "SECONDARY" Then
				adb.SendKey(TvKeys.BACK)
				Return Null
			End If
			If button = "MIDDLE" Then
				adb.SendKey(TvKeys.HOME)
				Return Null
			End If
			screenDownX = x
			screenDownY = y
			screenDownTime = DateTime.Now
			screenDragged = False
			MoveScreenCursor(x, y)
		Case "MOUSE_DRAGGED"
			If Abs(x - screenDownX) > 8 Or Abs(y - screenDownY) > 8 Then screenDragged = True
			MoveScreenCursor(x, y)
		Case "MOUSE_RELEASED"
			Dim button As String = ev.RunMethodJO("getButton", Null).RunMethod("toString", Null)
			If button <> "PRIMARY" Then Return Null
			screenCursor.SetVisibleAnimated(250, False)
			Dim x1 As Int = screenDownX * k
			Dim y1 As Int = screenDownY * k
			Dim duration As Long = Max(80, DateTime.Now - screenDownTime)
			If screenDragged Then
				adb.Shell("input swipe " & x1 & " " & y1 & " " & Round(x * k) & " " & Round(y * k) & " " & Min(duration, 1500))
			Else If duration > 600 Then
				adb.Shell("input swipe " & x1 & " " & y1 & " " & x1 & " " & y1 & " 800")
			Else
				adb.Shell("input tap " & x1 & " " & y1)
			End If
		Case "SCROLL"
			Dim dy As Double = ev.RunMethod("getDeltaY", Null)
			If dy = 0 Then Return Null
			Dim sx As Int = x * k
			Dim sy As Int = y * k
			Dim distance As Int = screenFrameH / 5
			If dy < 0 Then distance = -distance
			Dim ey As Int = Max(1, Min(screenFrameH - 1, sy + distance))
			adb.Shell("input swipe " & sx & " " & sy & " " & sx & " " & ey & " 150")
	End Select
	ev.RunMethod("consume", Null)
	Return Null
End Sub

Private Sub MoveScreenCursor (X As Double, Y As Double)
	screenCursor.SetLayoutAnimated(0, X - 14, Y - 14, 28, 28)
	screenCursor.Visible = True
End Sub

'================ Marquee (scrolling text on the TV) ================

Private Sub BuildMarquee (Page As B4XView)
	mqSettings = MarqueeCommand.LoadSettings

	'--- left: the form
	marqueeForm = xui.CreatePanel("")
	Page.AddView(marqueeForm, 16, 0, 470, 660)
	Dim f As B4XView = marqueeForm
	f.AddView(NewLabel(Tr("marquee_title"), 18, True, Theme.TEXT), 0, 0, 470, 30)

	txtMarquee.Initialize("MarqueeArea")
	txtMarquee.PromptText = Tr("marquee_placeholder")
	txtMarquee.WrapText = True
	txtMarquee.Text = mqSettings.Text
	txtMarquee.Style = "-fx-control-inner-background: " & Css(Theme.SURFACE) & "; -fx-background-color: " & Css(Theme.SURFACE) & _
		"; -fx-text-fill: " & Css(Theme.TEXT) & "; -fx-prompt-text-fill: " & Css(Theme.MUTED) & "; -fx-border-color: " & Css(Theme.BORDER) & _
		"; -fx-background-radius: 12; -fx-border-radius: 12; -fx-font-size: 15px;"
	f.AddView(txtMarquee, 0, 38, 470, 92)

	lblSpeed = NewLabel("", 13, True, Theme.MUTED)
	f.AddView(lblSpeed, 0, 140, 470, 22)
	sliderSpeed.Initialize("SpeedSlider")
	sliderSpeed.MinValue = MarqueeCommand.MIN_SPEED
	sliderSpeed.MaxValue = MarqueeCommand.MAX_SPEED
	sliderSpeed.Value = mqSettings.Speed
	f.AddView(sliderSpeed, 0, 164, 470, 24)

	lblSize = NewLabel("", 13, True, Theme.MUTED)
	f.AddView(lblSize, 0, 198, 470, 22)
	sliderSize.Initialize("SizeSlider")
	sliderSize.MinValue = MarqueeCommand.MIN_SIZE
	sliderSize.MaxValue = MarqueeCommand.MAX_SIZE
	sliderSize.Value = mqSettings.SizePercent
	f.AddView(sliderSize, 0, 222, 470, 24)

	f.AddView(NewLabel(Tr("marquee_text_color"), 13, True, Theme.MUTED), 0, 258, 470, 22)
	Dim textPalette() As Int = MarqueeCommand.TextColors
	fgButtons = ColorRow(f, 284, "fg", textPalette)
	f.AddView(NewLabel(Tr("marquee_back_color"), 13, True, Theme.MUTED), 0, 334, 470, 22)
	Dim backPalette() As Int = MarqueeCommand.BackColors
	bgButtons = ColorRow(f, 360, "bg", backPalette)

	f.AddView(NewLabel(Tr("marquee_font"), 13, True, Theme.MUTED), 0, 412, 470, 22)
	fontButtons = FontRow(f, 438)

	btnLeft = NewButton(f, 0, 490, 229, 42, "mq:left", False).SetCaption(Tr("marquee_left"), 13, True)
	btnRight = NewButton(f, 241, 490, 229, 42, "mq:right", False).SetCaption(Tr("marquee_right"), 13, True)
	btnRepeat = NewButton(f, 0, 540, 229, 42, "mq:repeat", False).SetCaption(Tr("marquee_repeat"), 13, True)
	btnOnce = NewButton(f, 241, 540, 229, 42, "mq:once", False).SetCaption(Tr("marquee_once"), 13, True)

	Dim play As RemoteButton = NewButton(f, 0, 600, 110, 52, "mq:play", False)
	play.SetBackground(Theme.PRIMARY).SetIcon(0xE037, 28).SetTextColor(xui.Color_White)
	NewButton(f, 120, 600, 110, 52, "mq:pause", False).SetIcon(0xE034, 28)
	NewButton(f, 240, 600, 110, 52, "mq:stop", False).SetIcon(0xE047, 28)
	NewButton(f, 360, 600, 110, 52, "mq:close", False).SetCaption(Tr("marquee_close"), 12, True)

	'--- right: preview, app on the TV, status
	marqueeSide = xui.CreatePanel("")
	Page.AddView(marqueeSide, 510, 0, 420, 600)
	Dim s As B4XView = marqueeSide
	s.AddView(NewLabel(Tr("marquee_preview"), 13, True, Theme.MUTED), 0, 0, 420, 22)
	previewBox = xui.CreatePanel("")
	s.AddView(previewBox, 0, 30, 420, 236)
	previewText = NewLabel("", 40, True, Theme.TEXT)
	previewText.SetTextAlignment("CENTER", "LEFT")
	Dim previewLabel As Label = previewText
	previewLabel.WrapText = False
	previewBox.AddView(previewText, 12, 0, 4000, 236)
	Dim clip As JavaObject = previewBox
	Dim rect As JavaObject
	rect.InitializeNewInstance("javafx.scene.shape.Rectangle", Array(420.0, 236.0))
	rect.RunMethod("setArcWidth", Array(24.0))
	rect.RunMethod("setArcHeight", Array(24.0))
	clip.RunMethod("setClip", Array(rect))

	lblApk = NewLabel("", 12, False, Theme.MUTED)
	s.AddView(lblApk, 0, 284, 420, 40)
	NewButton(s, 0, 330, 200, 40, "mq:chooseapk", False).SetCaption(Tr("marquee_choose_apk"), 13, True)
	NewButton(s, 210, 330, 210, 40, "mq:install", False).SetCaption(Tr("marquee_reinstall"), 13, True)
	lblMarqueeStatus = NewLabel(Tr("marquee_hint"), 13, False, Theme.MUTED)
	s.AddView(lblMarqueeStatus, 0, 384, 420, 80)
	UpdateMarqueeUI
End Sub

Private Sub LayoutMarquee (Width As Int, Height As Int)
	Dim total As Int = 470 + 40 + 420
	Dim sc As Float = Min(1, Min((Height - 16) / 600, (Width - 32) / total))
	Dim x0 As Float = (Width - total * sc) / 2
	marqueeForm.SetLayoutAnimated(0, x0 + 235 * sc - 235, Height / 2 - 300, 470, 600)
	marqueeSide.SetLayoutAnimated(0, x0 + (510 + 210) * sc - 210, Height / 2 - 300, 420, 600)
	SetScale(marqueeForm, sc)
	SetScale(marqueeSide, sc)
End Sub

'A row of round colour buttons; actions "mq:fg:0", "mq:bg:3"...
Private Sub ColorRow (Parent As B4XView, Top As Int, Kind As String, Palette() As Int) As List
	Dim result As List
	result.Initialize
	For i = 0 To Palette.Length - 1
		Dim b As RemoteButton = NewButton(Parent, i * 54, Top, 44, 44, "mq:" & Kind & ":" & i, False)
		b.SetBackground(Palette(i))
		result.Add(b)
	Next
	Return result
End Sub

'"Aa" written in each font of the Marquee; actions "mq:font:0"...
Private Sub FontRow (Parent As B4XView, Top As Int) As List
	Dim result As List
	result.Initialize
	Dim files() As String = MarqueeCommand.FontFiles
	Dim bw As Int = (470 - 8 * (files.Length - 1)) / files.Length
	For i = 0 To files.Length - 1
		Dim b As RemoteButton = NewButton(Parent, i * (bw + 8), Top, bw, 42, "mq:font:" & i, False)
		b.SetCaption("Aa", 18, True)
		b.Label.Font = MarqueeCommand.LoadFont(i, 20)
		result.Add(b)
	Next
	Return result
End Sub

Private Sub UpdateMarqueeUI
	lblSpeed.Text = Lang.Format("marquee_speed", Array As String(mqSettings.Speed))
	lblSize.Text = Lang.Format("marquee_size", Array As String(mqSettings.SizePercent))
	Dim textPalette() As Int = MarqueeCommand.TextColors
	Dim backPalette() As Int = MarqueeCommand.BackColors
	MarkColors(fgButtons, textPalette, mqSettings.TextColor)
	MarkColors(bgButtons, backPalette, mqSettings.BackColor)
	SetToggle(btnLeft, mqSettings.RightToLeft)
	SetToggle(btnRight, Not(mqSettings.RightToLeft))
	SetToggle(btnRepeat, mqSettings.Repeat)
	SetToggle(btnOnce, Not(mqSettings.Repeat))
	For i = 0 To fontButtons.Size - 1
		Dim fontButton As RemoteButton = fontButtons.Get(i)
		SetToggle(fontButton, i = mqSettings.FontIndex)
	Next
	'preview: same colours, text height in proportion to the preview height
	previewBox.SetColorAndBorder(mqSettings.BackColor, 1, Theme.BORDER, 12)
	previewText.TextColor = mqSettings.TextColor
	previewText.Font = MarqueeCommand.LoadFont(mqSettings.FontIndex, Max(10, 236 * mqSettings.SizePercent / 100 * 0.8))
	Dim text As String = txtMarquee.Text.Trim
	If text = "" Then text = Tr("marquee_placeholder")
	previewText.Text = text.Replace(CRLF, "   ")
	Dim apk As String = MarqueeApkPath
	If apk = "" Then
		lblApk.Text = Tr("marquee_no_apk")
	Else
		lblApk.Text = Lang.Format("marquee_apk", Array As String(apk))
	End If
End Sub

Private Sub MarkColors (Buttons As List, Palette() As Int, SelectedColor As Int)
	For i = 0 To Buttons.Size - 1
		Dim b As RemoteButton = Buttons.Get(i)
		If Palette(i) = SelectedColor Then
			Dim mark As Int = xui.Color_White
			If Palette(i) = 0xFFFFFFFF Or Palette(i) = 0xFFFFD60A Or Palette(i) = 0xFF64D2FF Or Palette(i) = 0xFF30D158 Then mark = xui.Color_Black
			b.SetIcon(0xE5CA, 22).SetTextColor(mark)
		Else
			b.SetCaption("", 12, False)
		End If
	Next
End Sub

Private Sub MarqueeArea_TextChanged (Old As String, New As String)
	UpdatePreviewText
End Sub

Private Sub UpdatePreviewText
	Dim text As String = txtMarquee.Text.Trim
	If text = "" Then text = Tr("marquee_placeholder")
	previewText.Text = text.Replace(CRLF, "   ")
End Sub

Private Sub SpeedSlider_ValueChange (Value As Double)
	Dim v As Int = Round(Value)
	If v = mqSettings.Speed Then Return
	mqSettings.Speed = v
	MarqueeSettingsChanged
End Sub

Private Sub SizeSlider_ValueChange (Value As Double)
	Dim v As Int = Round(Value)
	If v = mqSettings.SizePercent Then Return
	mqSettings.SizePercent = v
	MarqueeSettingsChanged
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
		Case "left", "right"
			mqSettings.RightToLeft = (parts(0) = "left")
			MarqueeSettingsChanged
		Case "repeat", "once"
			mqSettings.Repeat = (parts(0) = "repeat")
			MarqueeSettingsChanged
		Case "fg"
			Dim textColors() As Int = MarqueeCommand.TextColors
			mqSettings.TextColor = textColors(parts(1))
			MarqueeSettingsChanged
		Case "bg"
			Dim backColors() As Int = MarqueeCommand.BackColors
			mqSettings.BackColor = backColors(parts(1))
			MarqueeSettingsChanged
		Case "font"
			mqSettings.FontIndex = MarqueeCommand.CheckFont(parts(1))
			MarqueeSettingsChanged
		Case "chooseapk"
			ChooseMarqueeApk
		Case "install"
			marqueePending = ""
			InstallMarquee
	End Select
End Sub

'Saves the choices and, while playing, updates the TV after a short pause.
Private Sub MarqueeSettingsChanged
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
	If EnsureConnected = False Then Return
	MarqueeCommand.SaveSettings(mqSettings)
	marqueePending = Command
	adb.Query(MarqueeCommand.Build(Command, mqSettings), MarqueeCommand.COMMAND_TAG)
End Sub

Private Sub MarqueeResult (Output As String)
	If MarqueeCommand.NeedsInstall(Output) Then
		InstallMarquee
	Else
		lblMarqueeStatus.Text = Tr("marquee_sent")
	End If
End Sub

'APK of the Android app (it contains the Marquee screen): chosen by the user, or the one
'the B4A project builds next to this project.
Private Sub MarqueeApkPath As String
	Dim chosen As String = TvStore.GetSetting("marquee_apk", "")
	If chosen <> "" And File.Exists(File.GetFileParent(chosen), File.GetName(chosen)) Then Return chosen
	Dim candidates As List = Array(File.Combine(File.DirApp, "../../B4A/Objects/SmartTVRemote.apk"), _
		File.Combine(File.DirApp, "SmartTVRemote.apk"))
	For Each c As String In candidates
		If File.Exists(File.GetFileParent(c), File.GetName(c)) Then Return c
	Next
	Return ""
End Sub

Private Sub ChooseMarqueeApk
	Dim fc As FileChooser
	fc.Initialize
	fc.Title = Tr("marquee_choose_apk")
	fc.SetExtensionFilter("APK", Array As String("*.apk"))
	Dim path As String = fc.ShowOpen(GetForm)
	If path <> "" Then
		TvStore.SaveSetting("marquee_apk", path)
		UpdateMarqueeUI
	End If
End Sub

Private Sub InstallMarquee
	If EnsureConnected = False Then Return
	Dim apk As String = MarqueeApkPath
	If apk = "" Then
		lblMarqueeStatus.Text = Tr("marquee_no_apk")
		Return
	End If
	Dim dir As String = File.GetFileParent(apk)
	Dim name As String = File.GetName(apk)
	lblMarqueeStatus.Text = Lang.Format("marquee_installing", Array As String("0%"))
	adb.InstallApk(File.OpenInput(dir, name), File.Size(dir, name), MarqueeCommand.INSTALL_TAG)
End Sub

Private Sub MarqueeInstalled (Transfer As AdbTransfer)
	If Transfer.Success = False Then
		lblMarqueeStatus.Text = Lang.Format("marquee_install_failed", Array As String(Transfer.Message))
		Return
	End If
	lblMarqueeStatus.Text = Tr("marquee_installed")
	If marqueePending <> "" Then adb.Shell(MarqueeCommand.Build(marqueePending, mqSettings))
End Sub

'================ About ================

'Settings (language and theme) and About.
Private Sub BuildAbout (Page As B4XView)
	aboutCard = xui.CreatePanel("")
	Page.AddView(aboutCard, 0, 0, 640, ABOUT_HEIGHT)
	AddLanguageCard(aboutCard, 0, 0, 312)
	AddThemeCard(aboutCard, 328, 0, 312)
	AddAboutCards(aboutCard, 0, 156, 640)
End Sub

'Card with a title, a hint and the choices side by side.
Private Sub AddChoiceCard (Parent As B4XView, Left As Int, Top As Int, Width As Int, Title As String, Hint As String, Action As String, Codes As List, Names As List, Selected As String)
	Dim c As B4XView = AddInfoCard(Parent, Left, Top, Width, 140)
	c.AddView(NewLeftLabel(Title, 16, True, Theme.TEXT), 20, 12, Width - 40, 26)
	c.AddView(NewLeftLabel(Hint, 13, False, Theme.MUTED), 20, 40, Width - 40, 24)
	Dim box As B4XView = xui.CreatePanel("")
	c.AddView(box, 20, 80, Width - 40, 46)
	box.SetColorAndBorder(Theme.SURFACE_SOFT, 1, Theme.BORDER, 10)
	Dim itemWidth As Int = (Width - 48) / Codes.Size
	For i = 0 To Codes.Size - 1
		Dim code As String = Codes.Get(i)
		Dim choice As RemoteButton = NewButton(box, 4 + i * itemWidth, 4, itemWidth, 38, Action & ":" & code, True)
		choice.SetRadius(7).SetCaption(Names.Get(i), 13, True)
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
	Dim c As B4XView = AddInfoCard(Parent, Left, Top, Width, 84 + 5 * ABOUT_ROW)
	Dim iv As ImageView
	iv.Initialize("")
	Dim logo As B4XView = iv
	c.AddView(logo, 22, 20, 44, 44)
	Try
		logo.SetBitmap(xui.LoadBitmapResize(File.DirAssets, "smarttvremote.png", 44, 44, True))
	Catch
		Log(LastException) 'the page opens without the picture
	End Try
	c.AddView(NewLeftLabel(Tr("app_title"), 22, False, Theme.TEXT), 82, 0, Width - 100, 84)
	AddAboutRow(c, 0, Lang.Format("about_version", Array As String(AppInfo.VERSION)), AppInfo.SitePage, 0xE89E)
	AddAboutRow(c, 1, Tr("about_portfolio"), AppInfo.PORTFOLIO_URL, 0xE89E)
	AddAboutRow(c, 2, "LinkedIn", AppInfo.LINKEDIN_URL, 0xE89E)
	AddAboutRow(c, 3, Tr("about_privacy"), AppInfo.PrivacyPage, 0xE89E)
	AddAboutRow(c, 4, Tr("about_report"), AppInfo.ReportLink, 0xE0BE)

	Dim noteTop As Int = Top + 84 + 5 * ABOUT_ROW + 16
	Dim n As B4XView = AddInfoCard(Parent, Left, noteTop, Width, NOTE_HEIGHT)
	n.AddView(NewLeftLabel("Smart TV Remote", 14, False, Theme.TEXT), 22, 10, Width - 44, 22)
	n.AddView(NewLeftLabel(Lang.Format("about_author", Array As String(AppInfo.AUTHOR, AppInfo.YEAR)) & " " & AppInfo.AUTHOR_EMAIL, 14, False, Theme.MUTED), 22, 32, Width - 44, 22)
	n.AddView(NewLeftLabel(Tr("about_local"), 13, False, Theme.MUTED), 22, 54, Width - 44, 22)
	Dim icons As RemoteButton = NewButton(n, 14, 78, 280, 28, "url:" & AppInfo.ICONS_URL, True)
	icons.SetRadius(6)
	icons.Base.AddView(NewLeftLabel(Tr("about_icons"), 14, False, Theme.ACCENT), 8, 0, 268, 28)
	Return noteTop + NOTE_HEIGHT
End Sub

'One line of the card, which can be tapped. The first one is the version, with its own icon.
Private Sub AddAboutRow (Card As B4XView, Index As Int, Text As String, Url As String, Icon As Int)
	Dim w As Int = Card.Width
	Dim y As Int = 84 + Index * ABOUT_ROW
	Dim separator As B4XView = xui.CreatePanel("")
	Card.AddView(separator, 1, y, w - 2, 1)
	separator.Color = Theme.BORDER
	Dim h As Int = ABOUT_ROW - 2
	Dim row As RemoteButton = NewButton(Card, 1, y + 1, w - 2, h, "url:" & Url, True)
	Dim textLeft As Int = 21
	If Index = 0 Then
		row.Base.AddView(NewIconLabel(0xE86C, 22, Theme.ACCENT), 30, 0, 26, h)
		textLeft = 81
	End If
	'The last line follows the round corners of the card
	If Index = 4 Then row.SetRadius(13) Else row.SetRadius(0)
	row.Base.AddView(NewLeftLabel(Text, 14, False, Theme.TEXT), textLeft, 0, w - textLeft - 60, h)
	row.Base.AddView(NewIconLabel(Icon, 20, Theme.MUTED), w - 50, 0, 32, h)
End Sub

Private Sub AddInfoCard (Parent As B4XView, Left As Int, Top As Int, Width As Int, Height As Int) As B4XView
	Dim c As B4XView = xui.CreatePanel("")
	Parent.AddView(c, Left, Top, Width, Height)
	c.SetColorAndBorder(Theme.SURFACE, 1, Theme.BORDER, 14)
	Return c
End Sub

Private Sub NewLeftLabel (Text As String, Size As Float, Bold As Boolean, Color As Int) As B4XView
	Dim x As B4XView = NewLabel(Text, Size, Bold, Color)
	x.SetTextAlignment("CENTER", "LEFT")
	Return x
End Sub

Private Sub LayoutAbout (Width As Int, Height As Int)
	Dim s As Float = Min(1, (Height - 16) / ABOUT_HEIGHT)
	aboutCard.SetLayoutAnimated(0, (Width - 640) / 2, (Height - ABOUT_HEIGHT) / 2, 640, ABOUT_HEIGHT)
	SetScale(aboutCard, s)
End Sub

'================ Files ================

Private Sub BuildFiles (Page As B4XView)
	lblPcTitle = NewLabel(Tr("files_pc"), 16, True, Theme.TEXT)
	Page.AddView(lblPcTitle, 0, 0, 100, 26)
	lblTvTitle = NewLabel(Tr("files_tv"), 16, True, Theme.TEXT)
	Page.AddView(lblTvTitle, 0, 0, 100, 26)
	lblPcPath = NewLabel(pcPath, 12, False, Theme.MUTED)
	Page.AddView(lblPcPath, 0, 0, 100, 22)
	lblTvPath = NewLabel(tvPath, 12, False, Theme.MUTED)
	Page.AddView(lblTvPath, 0, 0, 100, 22)

	pcToolbar = xui.CreatePanel("")
	Page.AddView(pcToolbar, 0, 0, 400, 36)
	NewButton(pcToolbar, 0, 0, 44, 36, "pc:up", False).SetIcon(0xE5D8, 20)
	NewButton(pcToolbar, 52, 0, 44, 36, "pc:refresh", False).SetIcon(0xE5D5, 20)
	NewButton(pcToolbar, 104, 0, 44, 36, "pc:newfolder", False).SetIcon(0xE2CC, 20)
	NewButton(pcToolbar, 156, 0, 150, 36, "pc:choose", False).SetCaption(Tr("files_choose_folder"), 13, True)

	tvToolbar = xui.CreatePanel("")
	Page.AddView(tvToolbar, 0, 0, 400, 36)
	NewButton(tvToolbar, 0, 0, 44, 36, "tv:up", False).SetIcon(0xE5D8, 20)
	NewButton(tvToolbar, 52, 0, 44, 36, "tv:refresh", False).SetIcon(0xE5D5, 20)
	NewButton(tvToolbar, 104, 0, 44, 36, "tv:newfolder", False).SetIcon(0xE2CC, 20)
	NewButton(tvToolbar, 156, 0, 100, 36, "tv:rename", False).SetCaption(Tr("files_rename"), 13, True)
	NewButton(tvToolbar, 264, 0, 90, 36, "tv:delete", False).SetCaption(Tr("files_delete"), 13, True).SetTextColor(Theme.RED)

	lvPc = NewListView("lvPc", True)
	Page.AddView(lvPc, 0, 0, 100, 100)
	lvTv = NewListView("lvTv", True)
	Page.AddView(lvTv, 0, 0, 100, 100)
	EnableDrop(lvTv, "TvDrop")

	filesMiddle = xui.CreatePanel("")
	Page.AddView(filesMiddle, 0, 0, 120, 120)
	Dim toTv As RemoteButton = NewButton(filesMiddle, 0, 0, 120, 48, "files:totv", False)
	toTv.SetBackground(Theme.PRIMARY).SetCaption(Tr("files_to_tv") & "  " & Chr(0x203A), 12, True).SetTextColor(xui.Color_White)
	NewButton(filesMiddle, 0, 64, 120, 48, "files:topc", False).SetCaption(Chr(0x2039) & "  " & Tr("files_to_pc"), 12, True)

	lblDropHint = NewLabel(Tr("files_drop_hint") & " · " & Lang.Format("files_upload_target", Array As String(tvPath)), 12, False, Theme.MUTED)
	Page.AddView(lblDropHint, 0, 0, 100, 22)
	lblFilesStatus = NewLabel("", 12, False, Theme.MUTED)
	Page.AddView(lblFilesStatus, 0, 0, 100, 26)
End Sub

Private Sub LayoutFiles (Width As Int, Height As Int)
	Dim middle As Int = 140
	Dim paneW As Int = (Width - 48 - middle) / 2
	Dim leftX As Int = 16
	Dim rightX As Int = 16 + paneW + middle + 16
	Dim listTop As Int = 108
	Dim listH As Int = Height - listTop - 70
	lblPcTitle.SetLayoutAnimated(0, leftX, 0, paneW, 26)
	lblTvTitle.SetLayoutAnimated(0, rightX, 0, paneW, 26)
	lblPcPath.SetLayoutAnimated(0, leftX, 28, paneW, 22)
	lblTvPath.SetLayoutAnimated(0, rightX, 28, paneW, 22)
	pcToolbar.SetLayoutAnimated(0, leftX, 60, paneW, 36)
	tvToolbar.SetLayoutAnimated(0, rightX, 60, paneW, 36)
	SetBounds(lvPc, leftX, listTop, paneW, listH)
	SetBounds(lvTv, rightX, listTop, paneW, listH)
	filesMiddle.SetLayoutAnimated(0, leftX + paneW + 18, listTop + listH / 2 - 56, 120, 120)
	lblDropHint.SetLayoutAnimated(0, rightX, listTop + listH + 4, paneW, 22)
	lblFilesStatus.SetLayoutAnimated(0, leftX, Height - 34, Width - 32, 26)
	If pcEntries.Size > 0 Then RenderPcRows
	If tvEntries.Size > 0 Then RenderTvRows
End Sub

'--- computer side

Private Sub RenderPc
	pcEntries.Clear
	lblPcPath.Text = pcPath
	Dim names As List = File.ListFiles(pcPath)
	If names.IsInitialized Then
		Dim folders, files As List
		folders.Initialize
		files.Initialize
		For Each name As String In names
			If name.StartsWith(".") Then Continue
			Dim e As AdbFileEntry
			e.Initialize
			e.Name = name
			e.Path = File.Combine(pcPath, name)
			e.IsFolder = File.IsDirectory(pcPath, name)
			If e.IsFolder = False Then
				e.Size = File.Size(pcPath, name)
				e.Modified = File.LastModified(pcPath, name)
			End If
			If e.IsFolder Then folders.Add(e) Else files.Add(e)
		Next
		folders.SortTypeCaseInsensitive("Name", True)
		files.SortTypeCaseInsensitive("Name", True)
		pcEntries.AddAll(folders)
		pcEntries.AddAll(files)
	End If
	RenderPcRows
End Sub

Private Sub RenderPcRows
	lvPc.Items.Clear
	Dim w As Int = ViewWidth(lvPc) - 30
	For Each e As AdbFileEntry In pcEntries
		lvPc.Items.Add(EntryRow(e, w))
	Next
End Sub

Private Sub EntryRow (e As AdbFileEntry, Width As Int) As B4XView
	If e.IsFolder Or e.IsLink Then Return NewRow(Width, 0xE2C7, e.Name, "", Theme.TEXT)
	Return NewRow(Width, 0xE24D, e.Name, FormatSize(e.Size), Theme.TEXT)
End Sub

Private Sub lvPc_MouseClicked (EventData As MouseEvent)
	If EventData.ClickCount < 2 Then Return
	Dim i As Int = lvPc.SelectedIndex
	If i < 0 Or i >= pcEntries.Size Then Return
	Dim e As AdbFileEntry = pcEntries.Get(i)
	If e.IsFolder Then
		pcPath = e.Path
		RenderPc
	Else
		UploadEntries(Array(e))
	End If
End Sub

'--- TV side

Private Sub OpenTvFolder (Path As String)
	If EnsureConnected = False Then Return
	tvPath = Path
	lblTvPath.Text = Path
	lblDropHint.Text = Tr("files_drop_hint") & " · " & Lang.Format("files_upload_target", Array As String(Path))
	lvTv.Items.Clear
	tvEntries.Clear
	lblFilesStatus.Text = Tr("files_loading")
	adb.ListFolder(Path, FILES_TAG)
End Sub

Private Sub Tv_FolderListed (Tag As String, Folder As AdbFolder)
	If Tag <> FILES_TAG Or Folder.Path <> tvPath Then Return
	If Folder.Success = False Then
		lblFilesStatus.Text = Lang.Format("files_list_failed", Array As String(Folder.Message))
		Return
	End If
	filesLoaded = True
	tvEntries.Clear
	tvEntries.AddAll(Folder.Entries)
	RenderTvRows
	If tvEntries.Size = 0 Then lblFilesStatus.Text = Tr("files_empty") Else lblFilesStatus.Text = ""
End Sub

Private Sub RenderTvRows
	lvTv.Items.Clear
	Dim w As Int = ViewWidth(lvTv) - 30
	For Each e As AdbFileEntry In tvEntries
		lvTv.Items.Add(EntryRow(e, w))
	Next
End Sub

Private Sub lvTv_MouseClicked (EventData As MouseEvent)
	If EventData.ClickCount < 2 Then Return
	Dim i As Int = lvTv.SelectedIndex
	If i < 0 Or i >= tvEntries.Size Then Return
	Dim e As AdbFileEntry = tvEntries.Get(i)
	If e.IsFolder Or e.IsLink Then
		OpenTvFolder(e.Path & "/")
	Else
		DownloadEntries(Array(e))
	End If
End Sub

'--- transfers

Private Sub UploadEntries (Entries As List)
	If EnsureConnected = False Then Return
	For Each e As AdbFileEntry In Entries
		If e.IsFolder Then Continue
		UploadLocalFile(e.Path, e.Name, e.Size)
	Next
End Sub

Private Sub UploadLocalFile (FullPath As String, Name As String, Size As Long)
	Dim dir As String = File.GetFileParent(FullPath)
	Dim stream As InputStream = File.OpenInput(dir, File.GetName(FullPath))
	pendingUploads = pendingUploads + 1
	lblFilesStatus.Text = Lang.Format("files_uploading", Array As String(Name, "0%"))
	adb.Upload(stream, Size, adb.JoinPath(tvPath, Name), "upload:" & Name)
End Sub

Private Sub DownloadEntries (Entries As List)
	If EnsureConnected = False Then Return
	For Each e As AdbFileEntry In Entries
		If e.IsFolder Or e.IsLink Then Continue
		Dim out As OutputStream = File.OpenOutput(pcPath, e.Name, False)
		lblFilesStatus.Text = Lang.Format("files_downloading", Array As String(e.Name, "0%"))
		adb.Download(e.Path, out, e.Size, "download:" & e.Name)
	Next
End Sub

Private Sub SelectedEntries (lv As ListView, Entries As List) As List
	Dim result As List
	result.Initialize
	For Each i As Int In SelectedIndexes(lv)
		If i >= 0 And i < Entries.Size Then result.Add(Entries.Get(i))
	Next
	Return result
End Sub

'Text input dialog (JavaFX TextInputDialog). Returns "" when cancelled.
Private Sub AskText (Title As String, Value As String) As String
	Dim dialog As JavaObject
	dialog.InitializeNewInstance("javafx.scene.control.TextInputDialog", Array(Value))
	dialog.RunMethod("setTitle", Array(Tr("app_title")))
	dialog.RunMethod("setHeaderText", Array(Title))
	Dim res As JavaObject = dialog.RunMethod("showAndWait", Null)
	Dim present As Boolean = res.RunMethod("isPresent", Null)
	If present = False Then Return ""
	Dim text As String = res.RunMethod("get", Null)
	Return text.Trim
End Sub

Private Sub NewTvFolder
	If EnsureConnected = False Then Return
	Dim name As String = AskText(Tr("files_new_folder"), "")
	If name = "" Then Return
	If adb.IsValidName(name) = False Then
		lblFilesStatus.Text = Tr("files_invalid_name")
		Return
	End If
	adb.MakeFolder(adb.JoinPath(tvPath, name), FILEOP_TAG)
End Sub

Private Sub RenameTvSelection
	If EnsureConnected = False Then Return
	Dim selected As List = SelectedEntries(lvTv, tvEntries)
	If selected.Size <> 1 Then
		lblFilesStatus.Text = Tr("files_select_one")
		Return
	End If
	Dim e As AdbFileEntry = selected.Get(0)
	Dim name As String = AskText(Tr("files_rename"), e.Name)
	If name = "" Or name = e.Name Then Return
	If adb.IsValidName(name) = False Then
		lblFilesStatus.Text = Tr("files_invalid_name")
		Return
	End If
	adb.RenamePath(e.Path, adb.JoinPath(tvPath, name), FILEOP_TAG)
End Sub

Private Sub DeleteTvSelection
	If EnsureConnected = False Then Return
	Dim selected As List = SelectedEntries(lvTv, tvEntries)
	If selected.Size = 0 Then Return
	Dim names As StringBuilder
	names.Initialize
	Dim cmd As StringBuilder
	cmd.Initialize
	For Each e As AdbFileEntry In selected
		If names.Length > 0 Then names.Append(", ")
		names.Append(e.Name)
		cmd.Append("rm -rf ").Append(adb.QuoteArg(e.Path)).Append("; ")
	Next
	Dim sf As Object = xui.Msgbox2Async(Lang.Format("files_delete_confirm", Array As String(names.ToString)), Tr("files_delete"), Tr("files_delete"), "", Tr("close"), Null)
	Wait For (sf) Msgbox_Result (Result As Int)
	If Result <> xui.DialogResponse_Positive Then Return
	adb.Query(cmd.ToString & "echo done", DELETE_TAG)
End Sub

Private Sub TvDrop_Event (MethodName As String, Args() As Object) As Object
	Return HandleDrop(MethodName, Args, False)
End Sub

Private Sub AppsDrop_Event (MethodName As String, Args() As Object) As Object
	Return HandleDrop(MethodName, Args, True)
End Sub

'Accepts files dragged from the file explorer: uploads them, or installs APKs.
Private Sub HandleDrop (MethodName As String, Args() As Object, Install As Boolean) As Object
	Dim ev As JavaObject = Args(0)
	Dim eventType As String = ev.RunMethodJO("getEventType", Null).RunMethod("getName", Null)
	Dim board As JavaObject = ev.RunMethod("getDragboard", Null)
	Dim hasFiles As Boolean = board.RunMethod("hasFiles", Null)
	If hasFiles = False Then Return Null
	If eventType = "DRAG_OVER" Then
		Dim tm As JavaObject
		tm.InitializeStatic("javafx.scene.input.TransferMode")
		ev.RunMethod("acceptTransferModes", Array(tm.GetField("COPY_OR_MOVE")))
	Else If eventType = "DRAG_DROPPED" Then
		Dim files As List = board.RunMethod("getFiles", Null)
		For Each o As Object In files
			Dim f As JavaObject = o
			Dim isFolder As Boolean = f.RunMethod("isDirectory", Null)
			If isFolder Then Continue
			Dim fullPath As String = f.RunMethod("getAbsolutePath", Null)
			Dim name As String = f.RunMethod("getName", Null)
			Dim size As Long = f.RunMethod("length", Null)
			If Install Then
				If name.ToLowerCase.EndsWith(".apk") Then InstallApkFile(fullPath)
			Else
				If EnsureConnected Then UploadLocalFile(fullPath, name, size)
			End If
		Next
		ev.RunMethod("setDropCompleted", Array(True))
	End If
	ev.RunMethod("consume", Null)
	Return Null
End Sub

Private Sub EnableDrop (Target As B4XView, EventName As String)
	Dim jo As JavaObject = Target
	Dim handler As Object = jo.CreateEventFromUI("javafx.event.EventHandler", EventName, Null)
	jo.RunMethod("setOnDragOver", Array(handler))
	jo.RunMethod("setOnDragDropped", Array(handler))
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
	Else If Transfer.Tag.StartsWith("install:") Then
		lblAppsStatus.Text = Lang.Format("apps_installing", Array As String(name, progress))
	Else If Transfer.Tag.StartsWith("record:") Then
		lblRecordStatus.Text = Lang.Format("files_downloading", Array As String(name, progress))
	End If
End Sub

Private Sub Tv_TransferCompleted (Transfer As AdbTransfer)
	Dim name As String = TagName(Transfer.Tag)
	If Transfer.Tag = MarqueeCommand.INSTALL_TAG Then
		MarqueeInstalled(Transfer)
	Else If Transfer.Tag.StartsWith("download:") Then
		If Transfer.Success Then
			lblFilesStatus.Text = Lang.Format("files_saved", Array As String(File.Combine(pcPath, name)))
			RenderPc
		Else
			lblFilesStatus.Text = Lang.Format("files_failed", Array As String(Transfer.Message))
		End If
	Else If Transfer.Tag.StartsWith("upload:") Then
		pendingUploads = Max(0, pendingUploads - 1)
		If Transfer.Success Then
			lblFilesStatus.Text = Lang.Format("files_sent", Array As String(name))
		Else
			lblFilesStatus.Text = Lang.Format("files_failed", Array As String(Transfer.Message))
		End If
		If pendingUploads = 0 Then OpenTvFolder(tvPath)
	Else If Transfer.Tag.StartsWith("install:") Then
		If Transfer.Success Then
			lblAppsStatus.Text = Lang.Format("apps_installed", Array As String(name))
			RefreshApps
		Else
			lblAppsStatus.Text = Lang.Format("apps_install_failed", Array As String(Transfer.Message))
		End If
	Else If Transfer.Tag.StartsWith("record:") Then
		adb.Shell("rm -f " & RECORD_PATH)
		If Transfer.Success Then
			lblRecordStatus.Text = Lang.Format("tools_record_saved", Array As String(File.Combine(OutputFolder("Videos"), name)))
		Else
			lblRecordStatus.Text = Lang.Format("files_failed", Array As String(Transfer.Message))
		End If
	End If
End Sub

'"download:video.mp4" -> "video.mp4"
Private Sub TagName (Tag As String) As String
	Dim i As Int = Tag.IndexOf(":")
	If i < 0 Then Return Tag
	Return Tag.SubString(i + 1)
End Sub

'================ Apps ================

Private Sub BuildApps (Page As B4XView)
	appsToolbar = xui.CreatePanel("")
	Page.AddView(appsToolbar, 16, 0, 600, 40)
	appsToolbar.AddView(NewLabel(Tr("apps_title"), 16, True, Theme.TEXT), 0, 0, 200, 40)
	NewButton(appsToolbar, 210, 2, 44, 36, "apps:refresh", False).SetIcon(0xE5D5, 20)
	btnSystemApps = NewButton(appsToolbar, 262, 2, 160, 36, "apps:system", False).SetCaption(Tr("apps_show_system"), 13, True)
	Dim install As RemoteButton = NewButton(appsToolbar, 430, 2, 150, 36, "apps:install", False)
	install.SetBackground(Theme.PRIMARY).SetCaption(Tr("apps_install"), 13, True).SetTextColor(xui.Color_White)

	lvApps = NewListView("lvApps", False)
	Page.AddView(lvApps, 16, 52, 100, 100)
	EnableDrop(lvApps, "AppsDrop")

	appsActions = xui.CreatePanel("")
	Page.AddView(appsActions, 0, 0, 180, 200)
	NewButton(appsActions, 0, 0, 180, 44, "apps:open", False).SetCaption(Tr("apps_open"), 13, True)
	NewButton(appsActions, 0, 54, 180, 44, "apps:stop", False).SetCaption(Tr("apps_stop"), 13, True)
	NewButton(appsActions, 0, 108, 180, 44, "apps:uninstall", False).SetCaption(Tr("apps_uninstall"), 13, True).SetTextColor(Theme.RED)
	appsActions.AddView(NewLabel(Tr("apps_drop_hint"), 12, False, Theme.MUTED), 0, 162, 180, 40)

	lblAppsStatus = NewLabel("", 12, False, Theme.MUTED)
	Page.AddView(lblAppsStatus, 16, 0, 100, 26)
End Sub

Private Sub LayoutApps (Width As Int, Height As Int)
	appsToolbar.SetLayoutAnimated(0, 16, 0, Width - 32, 40)
	SetBounds(lvApps, 16, 52, Width - 32 - 200, Height - 52 - 44)
	appsActions.SetLayoutAnimated(0, Width - 196, 52, 180, 210)
	lblAppsStatus.SetLayoutAnimated(0, 16, Height - 36, Width - 32, 26)
	If appPackages.Size > 0 Then RenderApps
End Sub

Private Sub RefreshApps
	If EnsureConnected = False Then Return
	lblAppsStatus.Text = Tr("files_loading")
	If showSystemApps Then
		adb.Query("pm list packages", APPS_TAG)
	Else
		adb.Query("pm list packages -3", APPS_TAG)
	End If
End Sub

Private Sub ParseApps (Output As String)
	appPackages.Clear
	For Each line As String In Regex.Split("\n", Output)
		line = line.Trim
		If line.StartsWith("package:") Then appPackages.Add(line.SubString(8))
	Next
	appPackages.SortCaseInsensitive(True)
	appsLoaded = True
	RenderApps
	lblAppsStatus.Text = Lang.Format("apps_count", Array As String(appPackages.Size))
End Sub

Private Sub RenderApps
	lvApps.Items.Clear
	Dim w As Int = ViewWidth(lvApps) - 30
	For Each pkg As String In appPackages
		lvApps.Items.Add(NewRow(w, 0xE859, pkg, "", Theme.TEXT))
	Next
End Sub

Private Sub SelectedPackage As String
	Dim i As Int = lvApps.SelectedIndex
	If i < 0 Or i >= appPackages.Size Then Return ""
	Return appPackages.Get(i)
End Sub

Private Sub lvApps_MouseClicked (EventData As MouseEvent)
	If EventData.ClickCount = 2 And SelectedPackage <> "" Then adb.LaunchApp(SelectedPackage)
End Sub

Private Sub ChooseApk
	If EnsureConnected = False Then Return
	Dim fc As FileChooser
	fc.Initialize
	fc.Title = Tr("apps_install")
	fc.SetExtensionFilter("APK", Array As String("*.apk"))
	Dim path As String = fc.ShowOpen(GetForm)
	If path <> "" Then InstallApkFile(path)
End Sub

Private Sub InstallApkFile (FullPath As String)
	If EnsureConnected = False Then Return
	Dim dir As String = File.GetFileParent(FullPath)
	Dim name As String = File.GetName(FullPath)
	Dim stream As InputStream = File.OpenInput(dir, name)
	lblAppsStatus.Text = Lang.Format("apps_installing", Array As String(name, "0%"))
	adb.InstallApk(stream, File.Size(dir, name), "install:" & name)
End Sub

Private Sub UninstallSelected
	Dim pkg As String = SelectedPackage
	If pkg = "" Or EnsureConnected = False Then Return
	Dim sf As Object = xui.Msgbox2Async(Lang.Format("apps_uninstall_confirm", Array As String(pkg)), Tr("apps_uninstall"), Tr("apps_uninstall"), "", Tr("close"), Null)
	Wait For (sf) Msgbox_Result (Result As Int)
	If Result <> xui.DialogResponse_Positive Then Return
	adb.Query("pm uninstall " & pkg, UNINSTALL_TAG)
End Sub

'================ Tools ================

Private Sub BuildTools (Page As B4XView)
	'--- mirror with scrcpy
	mirrorCard = AddCard(Page)
	mirrorCard.AddView(NewLabel(Tr("tools_mirror"), 16, True, Theme.TEXT), 18, 12, 600, 28)
	mirrorCard.AddView(NewLabel(Tr("tools_mirror_hint"), 12, False, Theme.MUTED), 18, 40, 600, 22)
	lblScrcpyFolder = NewLabel("", 12, False, Theme.MUTED)
	mirrorCard.AddView(lblScrcpyFolder, 18, 70, 500, 22)
	NewButton(mirrorCard, 18, 100, 130, 38, "tools:scrcpydir", False).SetCaption(Tr("tools_choose"), 13, True)
	btnScreenOff = NewButton(mirrorCard, 158, 100, 190, 38, "tools:screenoff", False).SetCaption(Tr("tools_screen_off"), 13, True)
	btnOnTop = NewButton(mirrorCard, 358, 100, 170, 38, "tools:ontop", False).SetCaption(Tr("tools_on_top"), 13, True)
	Dim mirror As RemoteButton = NewButton(mirrorCard, 538, 100, 170, 38, "tools:mirror", False)
	mirror.SetBackground(Theme.PRIMARY).SetCaption(Tr("tools_open_mirror"), 13, True).SetTextColor(xui.Color_White)

	'--- screenshot
	shotCard = AddCard(Page)
	shotCard.AddView(NewLabel(Tr("tools_screenshot"), 16, True, Theme.TEXT), 18, 12, 300, 28)
	Dim shot As RemoteButton = NewButton(shotCard, 18, 48, 170, 38, "tools:screenshot", False)
	shot.SetBackground(Theme.PRIMARY).SetCaption(Tr("tools_take_screenshot"), 13, True).SetTextColor(xui.Color_White)
	NewButton(shotCard, 196, 48, 140, 38, "tools:shotfolder", False).SetCaption(Tr("tools_open_folder"), 13, True)
	Dim iv As ImageView
	iv.Initialize("")
	iv.PreserveRatio = True
	shotPreview = iv
	shotCard.AddView(shotPreview, 18, 100, 300, 160)

	'--- recording
	recordCard = AddCard(Page)
	recordCard.AddView(NewLabel(Tr("tools_record"), 16, True, Theme.TEXT), 18, 12, 300, 28)
	btnRecord = NewButton(recordCard, 18, 48, 190, 38, "tools:record", False)
	btnRecord.SetBackground(Theme.PRIMARY).SetCaption(Tr("tools_record_start"), 13, True).SetTextColor(xui.Color_White)
	NewButton(recordCard, 216, 48, 140, 38, "tools:recordfolder", False).SetCaption(Tr("tools_open_folder"), 13, True)
	lblRecordStatus = NewLabel("", 12, False, Theme.MUTED)
	recordCard.AddView(lblRecordStatus, 18, 96, 300, 60)

	lblToolsStatus = NewLabel("", 12, False, Theme.MUTED)
	Page.AddView(lblToolsStatus, 16, 0, 100, 26)
	UpdateToolsUI
End Sub

Private Sub LayoutTools (Width As Int, Height As Int)
	Dim w As Int = Width - 32
	mirrorCard.SetLayoutAnimated(0, 16, 0, w, 156)
	Dim half As Int = (w - 16) / 2
	Dim cardH As Int = Height - 156 - 16 - 44
	shotCard.SetLayoutAnimated(0, 16, 172, half, cardH)
	recordCard.SetLayoutAnimated(0, 32 + half, 172, half, cardH)
	shotPreview.SetLayoutAnimated(0, 18, 100, half - 36, Max(60, cardH - 116))
	lblRecordStatus.SetLayoutAnimated(0, 18, 96, half - 36, 60)
	lblToolsStatus.SetLayoutAnimated(0, 16, Height - 36, w, 26)
End Sub

Private Sub UpdateToolsUI
	Dim dir As String = TvStore.GetSetting("scrcpy_dir", "")
	If dir = "" Then
		lblScrcpyFolder.Text = Tr("tools_scrcpy_path")
	Else
		lblScrcpyFolder.Text = Lang.Format("tools_scrcpy_folder", Array As String(dir))
	End If
	SetToggle(btnScreenOff, TvStore.GetSetting("scrcpy_screen_off", "false") = "true")
	SetToggle(btnOnTop, TvStore.GetSetting("scrcpy_on_top", "false") = "true")
End Sub

Private Sub SetToggle (Button As RemoteButton, IsOn As Boolean)
	If IsOn Then
		Button.SetBackground(Theme.ACCENT_SOFT).SetTextColor(Theme.ACCENT)
	Else
		Button.SetBackground(Theme.SURFACE).SetTextColor(Theme.TEXT)
	End If
End Sub

Private Sub ToggleSetting (Key As String)
	Dim value As Boolean = TvStore.GetSetting(Key, "false") = "true"
	If value Then TvStore.SaveSetting(Key, "false") Else TvStore.SaveSetting(Key, "true")
	UpdateToolsUI
End Sub

Private Sub ChooseScrcpyFolder
	Dim dc As DirectoryChooser
	dc.Initialize
	dc.Title = Tr("tools_choose")
	Dim dir As String = dc.Show(GetForm)
	If dir <> "" Then
		TvStore.SaveSetting("scrcpy_dir", dir)
		UpdateToolsUI
	End If
End Sub

Private Sub ExeName (Name As String) As String
	If IsWindows Then Return Name & ".exe"
	Return Name
End Sub

'Connects the system adb to the TV, then starts scrcpy (mirror + mouse / keyboard control).
Private Sub OpenMirror
	If EnsureConnected = False Then Return
	Dim dir As String = TvStore.GetSetting("scrcpy_dir", "")
	Dim adbExe As String = "adb"
	If dir <> "" Then adbExe = File.Combine(dir, ExeName("adb"))
	Dim sh As Shell
	sh.Initialize("AdbConnect", adbExe, Array As String("connect", currentTv.Ip & ":" & currentTv.Port))
	If dir <> "" Then sh.WorkingDirectory = dir
	Try
		sh.Run(15000)
	Catch
		lblToolsStatus.Text = Lang.Format("tools_scrcpy_failed", Array As String(LastException.Message))
	End Try
End Sub

Private Sub AdbConnect_ProcessCompleted (Success As Boolean, ExitCode As Int, StdOut As String, StdErr As String)
	If Success = False Then
		lblToolsStatus.Text = Lang.Format("tools_scrcpy_failed", Array As String(StdErr))
		Return
	End If
	Dim dir As String = TvStore.GetSetting("scrcpy_dir", "")
	Dim exe As String = "scrcpy"
	If dir <> "" Then exe = File.Combine(dir, ExeName("scrcpy"))
	Dim args As List
	args.Initialize
	args.AddAll(Array As String("-s", currentTv.Ip & ":" & currentTv.Port, "--window-title", currentTv.Name))
	If TvStore.GetSetting("scrcpy_screen_off", "false") = "true" Then args.Add("--turn-screen-off")
	If TvStore.GetSetting("scrcpy_on_top", "false") = "true" Then args.Add("--always-on-top")
	Dim sh As Shell
	sh.Initialize("Scrcpy", exe, args)
	If dir <> "" Then sh.WorkingDirectory = dir
	Try
		sh.Run(-1)
		lblToolsStatus.Text = ""
	Catch
		lblToolsStatus.Text = Lang.Format("tools_scrcpy_failed", Array As String(LastException.Message))
	End Try
End Sub

Private Sub Scrcpy_ProcessCompleted (Success As Boolean, ExitCode As Int, StdOut As String, StdErr As String)
	If Success = False Or (ExitCode <> 0 And StdErr.Trim <> "") Then
		lblToolsStatus.Text = Lang.Format("tools_scrcpy_failed", Array As String(StdErr.Trim))
	End If
End Sub

Private Sub TakeScreenshot
	If EnsureConnected = False Then Return
	shotPending = True
	If screenBusy = False Then adb.CaptureScreen 'otherwise the next Screen frame is used
End Sub

Private Sub Tv_Screenshot (Png() As Byte)
	screenBusy = False
	If Png.Length < 100 Then Return
	If shotPending Then
		shotPending = False
		SaveScreenshot(Png)
	End If
	If currentSection = SECTION_SCREEN Then ShowScreenFrame(Png)
End Sub

Private Sub SaveScreenshot (Png() As Byte)
	Dim folder As String = OutputFolder("Pictures")
	Dim name As String = "tv_" & Timestamp & ".png"
	Dim out As OutputStream = File.OpenOutput(folder, name, False)
	out.WriteBytes(Png, 0, Png.Length)
	out.Close
	lastShotFolder = folder
	Dim stream As InputStream
	stream.InitializeFromBytesArray(Png, 0, Png.Length)
	Dim img As Image
	img.Initialize2(stream)
	stream.Close
	shotPreview.SetBitmap(img)
	lblToolsStatus.Text = Lang.Format("tools_screenshot_saved", Array As String(File.Combine(folder, name)))
End Sub

Private Sub ToggleRecording
	If EnsureConnected = False Then Return
	If isRecording = False Then
		isRecording = True
		adb.Shell("screenrecord --time-limit 180 " & RECORD_PATH)
		btnRecord.SetCaption(Tr("tools_record_stop"), 13, True)
		lblRecordStatus.Text = Tr("tools_recording")
	Else
		isRecording = False
		btnRecord.SetCaption(Tr("tools_record_start"), 13, True)
		adb.Shell("pkill -2 screenrecord || kill -2 $(pidof screenrecord)")
		Sleep(2000) 'let screenrecord finish writing the file
		Dim name As String = "tv_" & Timestamp & ".mp4"
		Dim out As OutputStream = File.OpenOutput(OutputFolder("Videos"), name, False)
		adb.Download(RECORD_PATH, out, -1, "record:" & name)
	End If
End Sub

'================ Actions ================

Private Sub Key_Click (Button As RemoteButton)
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
		Case "section"
			SelectSection(arg)
		Case "mq"
			HandleMarqueeAction(arg)
		Case "url"
			fx.ShowExternalDocument(arg)
		Case "sidebar"
			SetSidebarOpen(Not(sidebarOpen))
		Case "screen"
			If arg = "scrcpy" Then OpenMirror
		Case "send"
			SendText
		Case "scan"
			StartScan
		Case "manual"
			ConnectManual
		Case "language"
			'With a code: from Settings. Without: the button in the side bar, next language
			If arg = "" Then Lang.SetPreference(Lang.NextPreference) Else Lang.SetPreference(arg)
			BuildUI
		Case "theme"
			Theme.SetPreference(arg)
			BuildUI
		Case "pc"
			Select arg
				Case "up"
					Dim parent As String = File.GetFileParent(pcPath)
					If parent <> "" Then pcPath = parent
					RenderPc
				Case "refresh"
					RenderPc
				Case "newfolder"
					Dim name As String = AskText(Tr("files_new_folder"), "")
					If name <> "" And adb.IsValidName(name) Then
						File.MakeDir(pcPath, name)
						RenderPc
					End If
				Case "choose"
					Dim dc As DirectoryChooser
					dc.Initialize
					dc.InitialDirectory = pcPath
					Dim dir As String = dc.Show(GetForm)
					If dir <> "" Then pcPath = dir
					RenderPc
			End Select
		Case "tv"
			Select arg
				Case "up"
					OpenTvFolder(adb.ParentPath(tvPath))
				Case "refresh"
					OpenTvFolder(tvPath)
				Case "delete"
					DeleteTvSelection
				Case "newfolder"
					NewTvFolder
				Case "rename"
					RenameTvSelection
			End Select
		Case "files"
			If arg = "totv" Then UploadEntries(SelectedEntries(lvPc, pcEntries)) Else DownloadEntries(SelectedEntries(lvTv, tvEntries))
		Case "apps"
			Select arg
				Case "refresh"
					RefreshApps
				Case "system"
					showSystemApps = Not(showSystemApps)
					SetToggle(btnSystemApps, showSystemApps)
					RefreshApps
				Case "install"
					ChooseApk
				Case "open"
					If SelectedPackage <> "" And EnsureConnected Then adb.LaunchApp(SelectedPackage)
				Case "stop"
					If SelectedPackage <> "" And EnsureConnected Then adb.Shell("am force-stop " & SelectedPackage)
				Case "uninstall"
					UninstallSelected
			End Select
		Case "tools"
			Select arg
				Case "scrcpydir"
					ChooseScrcpyFolder
				Case "screenoff"
					ToggleSetting("scrcpy_screen_off")
				Case "ontop"
					ToggleSetting("scrcpy_on_top")
				Case "mirror"
					OpenMirror
				Case "screenshot"
					TakeScreenshot
				Case "shotfolder"
					fx.ShowExternalDocument(File.GetUri(OutputFolder("Pictures"), ""))
				Case "record"
					ToggleRecording
				Case "recordfolder"
					fx.ShowExternalDocument(File.GetUri(OutputFolder("Videos"), ""))
			End Select
	End Select
End Sub

Private Sub SendKey (Code As Int)
	If EnsureConnected Then adb.SendKey(Code)
End Sub

Private Sub EnsureConnected As Boolean
	If adb.IsConnected Then Return True
	lblRemoteStatus.Text = Tr("not_connected")
	lblScan.Text = Tr("not_connected")
	Return False
End Sub

'================ Real TV state ================

Private Sub QueryState
	If adb.IsConnected = False Then Return
	If stateQuerySince > 0 And DateTime.Now - stateQuerySince < 6000 Then Return
	stateQuerySince = DateTime.Now
	adb.Query(TvStateParser.QUERY_COMMAND, STATE_TAG)
End Sub

Private Sub StateTimer_Tick
	If currentSection = SECTION_REMOTE Then QueryState
End Sub

Private Sub Tv_QueryResult (Tag As String, Output As String)
	Select Tag
		Case MarqueeCommand.COMMAND_TAG
			MarqueeResult(Output)
		Case STATE_TAG
			stateQuerySince = 0
			TvStateParser.Parse(Output, tvState)
			UpdateStateIcons
		Case APPS_TAG
			ParseApps(Output)
		Case UNINSTALL_TAG
			lblAppsStatus.Text = Output.Trim
			RefreshApps
		Case DELETE_TAG
			OpenTvFolder(tvPath)
		Case FILEOP_TAG
			If Output.Contains(adb.OK_MARK) Then
				lblFilesStatus.Text = Tr("files_done")
			Else
				lblFilesStatus.Text = Lang.Format("files_op_failed", Array As String(Output.Trim))
			End If
			OpenTvFolder(tvPath)
	End Select
End Sub

Private Sub UpdateStateIcons
	If btnMute.IsInitialized = False Then Return
	If tvState.Muted = 1 Then
		btnMute.SetIcon(0xE04F, 24).SetTextColor(Theme.RED)
	Else
		btnMute.SetIcon(0xE050, 24).SetTextColor(Theme.TEXT)
	End If
	If tvState.Playing = 1 Then btnPlay.SetIcon(0xE034, 24) Else btnPlay.SetIcon(0xE037, 24)
	If tvState.Volume < 0 Then
		lblVolume.Text = Tr("vol")
	Else If tvState.Muted = 1 Then
		lblVolume.Text = Tr("vol") & CRLF & "0"
	Else
		lblVolume.Text = Tr("vol") & CRLF & tvState.Volume
	End If
	If adb.IsConnected And tvState.Awake <> 0 Then btnPower.SetTextColor(Theme.RED) Else btnPower.SetTextColor(Theme.MUTED)
End Sub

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
	filesLoaded = False
	appsLoaded = False
	currentTv = Device
	lblRemoteStatus.Text = Lang.Format("connecting_to", Array As String(Device.Name, Device.Ip))
	UpdateConnectionUI
	adb.Connect(Device.Ip, Device.Port, xui.DefaultFolder)
End Sub

Private Sub Tv_Connected
	isConnecting = False
	TvStore.SaveLast(currentTv)
	lblRemoteStatus.Text = Lang.Format("connected_to", Array As String(currentTv.Ip))
	UpdateConnectionUI
	RenderDevices
	If currentSection = SECTION_FILES Then OpenTvFolder(tvPath)
	If currentSection = SECTION_APPS Then RefreshApps
	If currentSection = SECTION_SCREEN Then RequestScreenFrame
	SetSidebarOpen(False)
	stateQuerySince = 0
	stateTimer.Enabled = True
	QueryState
End Sub

Private Sub Tv_Status (Code As String)
	If Code = adb.STATUS_AUTH_PROMPT Then
		lblRemoteStatus.Text = Tr("auth_prompt")
		lblScan.Text = Tr("auth_prompt")
	End If
End Sub

Private Sub Tv_Error (Message As String)
	Log("ADB: " & Message)
	Dim wasConnected As Boolean = (isConnecting = False)
	isConnecting = False
	stateTimer.Enabled = False
	tvState = TvStateParser.NewState
	stateQuerySince = 0
	isRecording = False
	UpdateConnectionUI
	UpdateStateIcons
	RenderDevices
	If Message = adb.ERROR_AUTH_REFUSED Then
		lblRemoteStatus.Text = Tr("auth_refused")
	Else If wasConnected Then
		lblRemoteStatus.Text = Tr("connection_lost")
	Else
		lblRemoteStatus.Text = Lang.Format("cannot_connect", Array As String(currentTv.Ip))
	End If
	lblScan.Text = lblRemoteStatus.Text
	screenBusy = False
	SetSidebarOpen(True)
End Sub
