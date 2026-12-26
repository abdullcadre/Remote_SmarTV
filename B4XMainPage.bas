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
'Each platform has its own interface:
'  B4A -> MobileRemote (phone remote, touchpad, keyboard, files, mirror)
'  B4J -> DesktopApp   (remote with keyboard shortcuts, file manager, apps, scrcpy, recording)
'This page only creates the right one and forwards the page events.

Sub Class_Globals
	Private Root As B4XView
	Private xui As XUI
	#If B4J
	Private app As DesktopApp
	#Else
	Private app As MobileRemote
	#End If
End Sub

Public Sub Initialize
	#If B4J
	xui.SetDataFolder("SmartTVRemote")
	#End If
	app.Initialize
End Sub

Private Sub B4XPage_Created (Root1 As B4XView)
	Root = Root1
	app.Start(Me, Root)
End Sub

#If B4J
Private Sub B4XPage_Resize (Width As Int, Height As Int)
	app.Resize(Width, Height)
End Sub

Private Sub B4XPage_CloseRequest As ResumableSub
	app.Closing
	Return True
End Sub
#Else
'Back key of the phone: closes what is open, then goes to the remote, then leaves the app.
Private Sub B4XPage_CloseRequest As ResumableSub
	Dim handled As Boolean = app.HandleBack
	Return Not(handled)
End Sub

Private Sub B4XPage_Background
	app.Background
End Sub

Private Sub B4XPage_Foreground
	app.Foreground
End Sub
#End If
