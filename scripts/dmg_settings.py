# Ustawienia dmgbuild — wygląd okna instalacyjnego.
# Użycie: dmgbuild -s scripts/dmg_settings.py -D app=... -D bg=... -D icon=... "Pobieracz" dist/Pobieracz.dmg
import os.path

app = defines["app"]
app_name = os.path.basename(app)

format = "UDZO"
files = [app]
symlinks = {"Aplikacje": "/Applications"}
hide_extension = [app_name]
icon = defines.get("icon")

background = defines["bg"]
window_rect = ((200, 150), (600, 400))
default_view = "icon-view"
show_status_bar = False
show_tab_view = False
show_toolbar = False
show_pathbar = False
show_sidebar = False
include_icon_view_settings = True
arrange_by = None
icon_size = 112
text_size = 13
icon_locations = {
    app_name: (150, 185),
    "Aplikacje": (450, 185),
}
