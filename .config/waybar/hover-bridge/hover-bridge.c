// hover-bridge: módulo CFFI de Waybar que avisa a Hyprland cuando un módulo de la
// barra gana o pierde el estado :hover (ver hypr/sources/waybar_dials.lua).
//
// Waybar pone GTK_STATE_FLAG_PRELIGHT en la etiqueta del módulo al entrar el ratón:
// es el estado que dispara `#backlight:hover` en style.css. El CSS no puede ejecutar
// nada y el estado no se ve desde fuera del proceso, de ahí que esto corra dentro.
//
// Compilar con `make`. Si el .so no está, Waybar solo avisa y sigue sin él.

#include <string.h>
#include <sys/socket.h>
#include <sys/time.h>
#include <sys/un.h>
#include <unistd.h>

#include "waybar_cffi_module.h"

const size_t wbcffi_version = 2;

typedef struct {
    GtkWidget *root;
    guint      idle_id;
} HoverBridge;

// Equivale a `hyprctl eval`, sin lanzar un proceso. Esperar la respuesta mantiene el
// orden al pasar de un módulo a otro: primero la salida del anterior, luego la entrada.
static void hypr_eval(const char *lua) {
    const char *runtime   = g_getenv("XDG_RUNTIME_DIR");
    const char *signature = g_getenv("HYPRLAND_INSTANCE_SIGNATURE");
    if (!runtime || !signature) {
        return;
    }

    struct sockaddr_un addr = {.sun_family = AF_UNIX};
    g_snprintf(addr.sun_path, sizeof addr.sun_path, "%s/hypr/%s/.socket.sock", runtime, signature);

    int fd = socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0);
    if (fd < 0) {
        return;
    }

    // Esto corre en el hilo de GTK: si Hyprland no contesta, la barra no se cuelga
    struct timeval timeout = {.tv_usec = 100000};
    setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &timeout, sizeof timeout);
    setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &timeout, sizeof timeout);

    g_autofree char *request = g_strdup_printf("/eval %s", lua);
    char             reply[64];
    if (connect(fd, (struct sockaddr *)&addr, sizeof addr) == 0 &&
        send(fd, request, strlen(request), MSG_NOSIGNAL) > 0) {
        recv(fd, reply, sizeof reply, 0);
    }
    close(fd);
}

static void on_state_changed(GtkWidget *label, GtkStateFlags previous, gpointer data) {
    gboolean hovered     = (gtk_widget_get_state_flags(label) & GTK_STATE_FLAG_PRELIGHT) != 0;
    gboolean was_hovered = (previous & GTK_STATE_FLAG_PRELIGHT) != 0;

    if (hovered != was_hovered) {
        g_autofree char *call = g_strdup_printf("waybar_hover(\"%s\", %s)",
                                                gtk_widget_get_name(label),
                                                hovered ? "true" : "false");
        hypr_eval(call);
    }
}

// Solo las etiquetas de los módulos reciben PRELIGHT, y su nombre es el del módulo
static void watch_labels(GtkWidget *widget, gpointer data) {
    if (GTK_IS_LABEL(widget)) {
        g_signal_connect(widget, "state-flags-changed", G_CALLBACK(on_state_changed), NULL);
    } else if (GTK_IS_CONTAINER(widget)) {
        gtk_container_forall(GTK_CONTAINER(widget), watch_labels, NULL);
    }
}

static gboolean on_bar_ready(gpointer data) {
    HoverBridge *bridge = data;

    bridge->idle_id = 0;
    watch_labels(gtk_widget_get_toplevel(bridge->root), NULL);
    return G_SOURCE_REMOVE;
}

void *wbcffi_init(const wbcffi_init_info *init_info, const wbcffi_config_entry *config_entries,
                  size_t config_entries_len) {
    HoverBridge *bridge = g_new0(HoverBridge, 1);
    bridge->root        = GTK_WIDGET(init_info->get_root_widget(init_info->obj));

    // No pinta nada: oculto no ocupa tampoco el hueco de "spacing"
    gtk_widget_set_no_show_all(bridge->root, TRUE);
    gtk_widget_hide(bridge->root);

    // El resto de módulos aún se están creando
    bridge->idle_id = g_idle_add(on_bar_ready, bridge);
    return bridge;
}

void wbcffi_deinit(void *instance) {
    HoverBridge *bridge = instance;

    if (bridge->idle_id != 0) {
        g_source_remove(bridge->idle_id);
    }
    g_free(bridge);
}
