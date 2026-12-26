B4A=true
Group=UI
ModulesStructureVersion=1
Type=Class
Version=9.85
@EndOfDesignText@
'RemoteButton - reusable rounded button built in code (panel + label).
'Press feedback: darker colour, ripple circle and a short haptic vibration.
'
'Usage:
'  Dim b As RemoteButton
'  b.Initialize(Me, "Key")
'  b.Create(Parent, 10dip, 10dip, 56dip, 56dip, "my_action", False).SetIcon(0xE8AC, 26)
'  Private Sub Key_Click (Button As RemoteButton)
'      Log(Button.Action)
'  End Sub
#Event: Click (Button As RemoteButton)

Sub Class_Globals
	Private xui As XUI
	Private mCallBack As Object
	Private mEventName As String
	Private mBase As B4XView
	Private mLabel As B4XView
	Private mAction As String
	Private mFlat As Boolean
	Private mColor As Int
	Private mRadius As Int
	Public Tag As Object
End Sub

Public Sub Initialize (Callback As Object, EventName As String)
	mCallBack = Callback
	mEventName = EventName
End Sub

'Creates the views inside Parent (pixel coordinates).
'Flat buttons have a transparent background and no border.
Public Sub Create (Parent As B4XView, Left As Int, Top As Int, Width As Int, Height As Int, Action As String, Flat As Boolean) As RemoteButton
	mAction = Action
	mFlat = Flat
	mRadius = Min(Width, Height) / 2
	If Flat Then mColor = xui.Color_Transparent Else mColor = Theme.SURFACE
	mBase = xui.CreatePanel("base")
	Parent.AddView(mBase, Left, Top, Width, Height)
	Paint(False)

	Dim lbl As Label
	lbl.Initialize("")
	mLabel = lbl
	mLabel.TextColor = Theme.TEXT
	mLabel.SetTextAlignment("CENTER", "CENTER")
	#If B4J
	Dim jo As JavaObject = lbl
	jo.RunMethod("setMouseTransparent", Array(True))
	#End If
	mBase.AddView(mLabel, 0, 0, Width, Height)
	Return Me
End Sub

'Shows a Material Icons glyph (code point, e.g. 0xE88A for "home").
Public Sub SetIcon (CodePoint As Int, Size As Float) As RemoteButton
	mLabel.Font = xui.CreateMaterialIcons(Size)
	mLabel.Text = Chr(CodePoint)
	Return Me
End Sub

Public Sub SetCaption (Text As String, Size As Float, Bold As Boolean) As RemoteButton
	If Bold Then mLabel.Font = xui.CreateDefaultBoldFont(Size) Else mLabel.Font = xui.CreateDefaultFont(Size)
	mLabel.Text = Text
	Return Me
End Sub

Public Sub SetTextColor (Color As Int) As RemoteButton
	mLabel.TextColor = Color
	Return Me
End Sub

Public Sub SetBackground (Color As Int) As RemoteButton
	mColor = Color
	Paint(False)
	Return Me
End Sub

'Corner radius in pixels, for buttons that are not round (rows and choices).
Public Sub SetRadius (Radius As Int) As RemoteButton
	mRadius = Radius
	Paint(False)
	Return Me
End Sub

Public Sub getBase As B4XView
	Return mBase
End Sub

Public Sub getLabel As B4XView
	Return mLabel
End Sub

Public Sub getAction As String
	Return mAction
End Sub

Public Sub setAction (Value As String)
	mAction = Value
End Sub

Private Sub Paint (Pressed As Boolean)
	Dim c As Int = mColor
	If Pressed Then
		If mColor = Theme.PRIMARY Then c = Theme.PRIMARY_PRESSED Else c = Theme.PRESSED
	End If
	If mFlat Then
		mBase.SetColorAndBorder(c, 0, 0, mRadius)
	Else
		mBase.SetColorAndBorder(c, 1dip, Theme.BORDER, mRadius)
	End If
End Sub

Private Sub base_Touch (Action As Int, X As Float, Y As Float)
	If Action = mBase.TOUCH_ACTION_DOWN Then
		Paint(True)
		Haptic(mBase)
		Ripple
	Else If Action = mBase.TOUCH_ACTION_UP Then
		Paint(False)
		If X >= 0 And Y >= 0 And X <= mBase.Width And Y <= mBase.Height Then
			Dim subName As String = mEventName & "_Click"
			If xui.SubExists(mCallBack, subName, 1) Then CallSub2(mCallBack, subName, Me)
		End If
	Else If Action = 3 Then
		'Android cancelled the touch because the page started to scroll
		Paint(False)
	End If
End Sub

'Light circle that grows from the centre and fades out.
Private Sub Ripple
	Dim d As Int = Min(mBase.Width, mBase.Height)
	Dim c As B4XView = xui.CreatePanel("")
	mBase.AddView(c, mBase.Width / 2, mBase.Height / 2, 0, 0)
	c.SetColorAndBorder(Theme.RIPPLE, 0, 0, d / 2)
	c.SetLayoutAnimated(220, (mBase.Width - d) / 2, (mBase.Height - d) / 2, d, d)
	Sleep(120)
	c.SetVisibleAnimated(300, False)
	Sleep(320)
	c.RemoveViewFromParent
End Sub

'Short vibration using the view's haptic feedback (no permission needed). Android only.
Public Sub Haptic (View As B4XView)
	#If B4A
	Dim jo As JavaObject = View
	jo.RunMethod("performHapticFeedback", Array(1))
	#End If
End Sub
