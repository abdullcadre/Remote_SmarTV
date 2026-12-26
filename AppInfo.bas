B4A=true
Group=Utils
ModulesStructureVersion=1
Type=StaticCode
Version=9.85
@EndOfDesignText@
'AppInfo - application and author information shown in the About screens.
'Change these values in one place.

Sub Process_Globals
	Public Const VERSION As String = "1.4.0"
	Public Const AUTHOR As String = "Abdul Cadre"
	Public Const AUTHOR_EMAIL As String = "abdullcadre@gmail.com"
	Public Const YEAR As String = "2026"
	Public Const PORTFOLIO_URL As String = "https://abdullcadre.github.io/"
	Public Const LINKEDIN_URL As String = "https://www.linkedin.com/in/abdullcadre"
	Public Const REPOSITORY_URL As String = "https://github.com/abdullcadre/Remote_SmarTV"
	Private Const SITE_URL As String = "https://abdullcadre.github.io/smarttvremote/"
End Sub

'Page of the app, in the language of the interface.
Public Sub SitePage As String
	If Lang.CurrentLanguage = "pt" Then Return SITE_URL
	Return SITE_URL & "en/"
End Sub

Public Sub PrivacyPage As String
	If Lang.CurrentLanguage = "pt" Then Return SITE_URL & "privacidade.html"
	Return SITE_URL & "en/privacy.html"
End Sub

Public Sub ReportLink As String
	Return "mailto:" & AUTHOR_EMAIL & "?subject=Smart%20TV%20Remote%20" & VERSION
End Sub
