B4A=true
Group=UI
ModulesStructureVersion=1
Type=StaticCode
Version=9.85
@EndOfDesignText@
'SystemBars - dark status / navigation bars with light icons, and the size of the
'system bars that overlap the page on edge-to-edge screens (Android only).

Sub Process_Globals
End Sub

'Paints the status and navigation bars with Color and makes their icons light.
Public Sub ApplyDark (Root As B4XView, Color As Int)
	#If B4A
	Dim jo As JavaObject
	jo.InitializeStatic(Application.PackageName & ".systembars")
	jo.RunMethod("applyDark", Array(Root, Color))
	#End If
End Sub

'Returns {top, bottom} in pixels: how much of the page is covered by the system bars.
'Call it after the page is visible (e.g. after Sleep(100) in B4XPage_Created).
Public Sub GetInsets (Root As B4XView) As Int()
	#If B4A
	Dim jo As JavaObject
	jo.InitializeStatic(Application.PackageName & ".systembars")
	Return jo.RunMethod("insets", Array(Root))
	#Else
	Return Array As Int(0, 0)
	#End If
End Sub

#If B4A
#If JAVA
public static void applyDark(android.view.View root, int color) {
	android.app.Activity act = (android.app.Activity) root.getContext();
	android.view.Window w = act.getWindow();
	int sdk = android.os.Build.VERSION.SDK_INT;
	if (sdk >= 21) {
		w.clearFlags(android.view.WindowManager.LayoutParams.FLAG_TRANSLUCENT_STATUS
			| android.view.WindowManager.LayoutParams.FLAG_TRANSLUCENT_NAVIGATION);
		w.addFlags(android.view.WindowManager.LayoutParams.FLAG_DRAWS_SYSTEM_BAR_BACKGROUNDS);
		w.setStatusBarColor(color);
		w.setNavigationBarColor(color);
	}
	if (sdk >= 30) {
		android.view.WindowInsetsController c = w.getInsetsController();
		if (c != null) c.setSystemBarsAppearance(0,
			android.view.WindowInsetsController.APPEARANCE_LIGHT_STATUS_BARS
			| android.view.WindowInsetsController.APPEARANCE_LIGHT_NAVIGATION_BARS);
	} else if (sdk >= 23) {
		android.view.View d = w.getDecorView();
		int f = d.getSystemUiVisibility() & ~android.view.View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR;
		if (sdk >= 26) f &= ~android.view.View.SYSTEM_UI_FLAG_LIGHT_NAVIGATION_BAR;
		d.setSystemUiVisibility(f);
	}
	w.getDecorView().setBackgroundColor(color);
}

public static int[] insets(android.view.View root) {
	int[] r = new int[] {0, 0};
	if (android.os.Build.VERSION.SDK_INT < 23) return r;
	android.view.WindowInsets ins = root.getRootWindowInsets();
	if (ins == null) return r;
	int[] loc = new int[2];
	root.getLocationOnScreen(loc);
	int screenH = root.getRootView().getHeight();
	r[0] = Math.max(0, ins.getSystemWindowInsetTop() - loc[1]);
	r[1] = Math.max(0, (loc[1] + root.getHeight()) - (screenH - ins.getSystemWindowInsetBottom()));
	return r;
}
#End If
#End If
