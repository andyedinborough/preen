#include <stddef.h>
#include <stdint.h>
#ifdef _WIN32
#include <windows.h>
#endif

int32_t preen_drag_install(void) { return 0; }
void preen_drag_set_accept(int32_t accept) { (void)accept; }
int32_t preen_drag_hovering(void) { return 0; }
int32_t preen_drag_take_drop(uint8_t *out, size_t cap) {
    (void)out;
    (void)cap;
    return 0;
}
int32_t preen_drag_begin(const uint8_t *payload, size_t len) {
    (void)payload;
    (void)len;
    return 0;
}
int32_t preen_drag_take_promise(uint8_t *out, size_t cap) {
    (void)out;
    (void)cap;
    return 0;
}
uint32_t preen_highlight_rgb(void) { return 0x0a64d8u; }

int32_t preen_drag_finish(uint64_t promise_id, int32_t ok) {
    (void)promise_id;
    (void)ok;
    return 0;
}

int32_t preen_menu_install(void) { return 0; }
int32_t preen_menu_import_pending(void) { return 0; }
int32_t preen_menu_take_import(void) { return 0; }
int32_t preen_menu_about_pending(void) { return 0; }
int32_t preen_menu_take_about(void) { return 0; }
int32_t preen_menu_update_pending(void) { return 0; }
int32_t preen_menu_take_update(void) { return 0; }
int32_t preen_menu_list_apps(const uint8_t *name, size_t name_len, uint8_t *out, size_t cap) {
    (void)name;
    (void)name_len;
    (void)out;
    (void)cap;
    return -1;
}
int32_t preen_menu_choose_app(uint8_t *out, size_t cap) {
    (void)out;
    (void)cap;
    return -1;
}
int32_t preen_menu_content_frame(float *out, size_t cap) {
    (void)out;
    (void)cap;
    return 0;
}
int32_t preen_menu_screen_frame(float *out, size_t cap) {
    (void)out;
    (void)cap;
    return 0;
}
int32_t preen_menu_y_up(void) { return 0; }
int32_t preen_menu_watch(int32_t on) {
    (void)on;
    return 0;
}
int32_t preen_menu_dismiss_pending(void) { return 0; }
int32_t preen_menu_take_dismiss(void) { return 0; }

int32_t preen_menu_dark(void) {
#ifdef _WIN32
    HMODULE adv = LoadLibraryW(L"advapi32.dll");
    if (!adv) return 0;
    typedef LONG (WINAPI *PreenRegGetValueW)(HKEY, LPCWSTR, LPCWSTR, DWORD, LPDWORD, PVOID, LPDWORD);
    PreenRegGetValueW get = (PreenRegGetValueW)(void *)GetProcAddress(adv, "RegGetValueW");
    DWORD value = 1;
    DWORD size = sizeof(value);
    LONG rc = get ? get(HKEY_CURRENT_USER, L"Software\\Microsoft\\Windows\\CurrentVersion\\Themes\\Personalize", L"AppsUseLightTheme", 0x00000010u, NULL, &value, &size) : 1;
    FreeLibrary(adv);
    if (rc != 0) return 0;
    return value == 0 ? 1 : 0;
#else
    return 0;
#endif
}
