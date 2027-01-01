#include "my_application.h"

#include <cstring>

#include <flutter_linux/flutter_linux.h>

#include "flutter/generated_plugin_registrant.h"

static constexpr char kWakeLockChannelName[] = "com.mulingo.app/wakelock";

struct _MyApplication {
  GtkApplication parent_instance;
  char** dart_entrypoint_arguments;
  GtkWindow* main_window;
  FlMethodChannel* wakelock_channel;
  guint wakelock_cookie;
  gboolean wakelock_desired;
};

G_DEFINE_TYPE(MyApplication, my_application, GTK_TYPE_APPLICATION)

void my_application_set_wakelock(MyApplication* self, gboolean enabled) {
  if (self == nullptr) {
    return;
  }
  self->wakelock_desired = enabled ? TRUE : FALSE;
  if (enabled) {
    if (self->wakelock_cookie == 0) {
      self->wakelock_cookie = gtk_application_inhibit(
          GTK_APPLICATION(self), self->main_window,
          GTK_APPLICATION_INHIBIT_IDLE, "Practicing music in Mulingo");
    }
  } else {
    if (self->wakelock_cookie != 0) {
      gtk_application_uninhibit(GTK_APPLICATION(self), self->wakelock_cookie);
      self->wakelock_cookie = 0;
    }
  }
}

static void window_destroy_cb(MyApplication* self, GtkWidget* widget) {
  if (self->main_window == GTK_WINDOW(widget)) {
    self->main_window = nullptr;
  }
  my_application_set_wakelock(self, FALSE);
}

static void wakelock_method_call_cb(FlMethodChannel* channel,
                                    FlMethodCall* method_call,
                                    gpointer user_data) {
  MyApplication* self = MY_APPLICATION(user_data);
  const gchar* method = fl_method_call_get_name(method_call);
  g_autoptr(GError) error = nullptr;

  if (strcmp(method, "setEnabled") == 0) {
    gboolean enabled = TRUE;
    FlValue* args = fl_method_call_get_args(method_call);
    if (args != nullptr && fl_value_get_type(args) == FL_VALUE_TYPE_MAP) {
      FlValue* val = fl_value_lookup_string(args, "enabled");
      if (val != nullptr && fl_value_get_type(val) == FL_VALUE_TYPE_BOOL) {
        enabled = fl_value_get_bool(val) ? TRUE : FALSE;
      }
    } else if (args != nullptr &&
               fl_value_get_type(args) == FL_VALUE_TYPE_BOOL) {
      enabled = fl_value_get_bool(args) ? TRUE : FALSE;
    }
    my_application_set_wakelock(self, enabled);
    if (!fl_method_call_respond_success(method_call, nullptr, &error)) {
      g_warning("Failed to respond to wakelock setEnabled: %s", error->message);
    }
  } else {
    if (!fl_method_call_respond_not_implemented(method_call, &error)) {
      g_warning("Failed to respond not_implemented on wakelock: %s",
                error->message);
    }
  }
}

// Called when first Flutter frame received.
static void first_frame_cb(MyApplication* self, FlView* view) {
  gtk_widget_show(gtk_widget_get_toplevel(GTK_WIDGET(view)));
  // Re-attempt idle inhibit now that the GtkWindow is mapped & visible.
  if (self->wakelock_desired && self->wakelock_cookie == 0) {
    my_application_set_wakelock(self, TRUE);
  }
}

// Implements GApplication::activate.
static void my_application_activate(GApplication* application) {
  MyApplication* self = MY_APPLICATION(application);

  GtkWindow* window =
      GTK_WINDOW(gtk_application_window_new(GTK_APPLICATION(application)));
  self->main_window = window;
  g_signal_connect_swapped(window, "destroy", G_CALLBACK(window_destroy_cb),
                           self);
  gtk_window_set_default_size(window, 1280, 720);

  // If you want to use a header bar, uncomment the following lines.
  // Header bars are commonly used in GNOME based desktop environments and
  // allow additional widgets to be added to the title bar.
  // See https://docs.gtk.org/gtk3/class.HeaderBar.html
  // GtkHeaderBar* header_bar = GTK_HEADER_BAR(gtk_header_bar_new());
  // gtk_widget_show(GTK_WIDGET(header_bar));
  // gtk_header_bar_set_show_close_button(header_bar, TRUE);
  // gtk_window_set_titlebar(window, GTK_WIDGET(header_bar));

  gtk_window_set_title(window, "mulingo");

  g_autoptr(FlDartProject) project = fl_dart_project_new();
  fl_dart_project_set_dart_entrypoint_arguments(
      project, self->dart_entrypoint_arguments);

  FlView* view = fl_view_new(project);
  GdkRGBA background_color;
  // Background defaults to black, override it here if necessary, e.g. #00000000
  // for transparent.
  gdk_rgba_parse(&background_color, "#000000");
  fl_view_set_background_color(view, &background_color);
  gtk_widget_show(GTK_WIDGET(view));
  gtk_container_add(GTK_CONTAINER(window), GTK_WIDGET(view));

  // Show the window when Flutter renders.
  // Requires the view to be realized so we can start rendering.
  g_signal_connect_swapped(view, "first-frame", G_CALLBACK(first_frame_cb),
                           self);
  gtk_widget_realize(GTK_WIDGET(view));

  fl_register_plugins(FL_PLUGIN_REGISTRY(view));

  // Register native display-idle wake lock channel.
  if (self->wakelock_channel != nullptr) {
    fl_method_channel_set_method_call_handler(self->wakelock_channel, nullptr,
                                              nullptr, nullptr);
    g_clear_object(&self->wakelock_channel);
  }
  FlBinaryMessenger* messenger =
      fl_engine_get_binary_messenger(fl_view_get_engine(view));
  g_autoptr(FlStandardMethodCodec) codec = fl_standard_method_codec_new();
  self->wakelock_channel = fl_method_channel_new(
      messenger, kWakeLockChannelName, FL_METHOD_CODEC(codec));
  fl_method_channel_set_method_call_handler(
      self->wakelock_channel, wakelock_method_call_cb, self, nullptr);

  gtk_widget_grab_focus(GTK_WIDGET(view));
}

// Implements GApplication::local_command_line.
static gboolean my_application_local_command_line(GApplication* application,
                                                  gchar*** arguments,
                                                  int* exit_status) {
  MyApplication* self = MY_APPLICATION(application);
  // Strip out the first argument as it is the binary name.
  self->dart_entrypoint_arguments = g_strdupv(*arguments + 1);

  g_autoptr(GError) error = nullptr;
  if (!g_application_register(application, nullptr, &error)) {
    g_warning("Failed to register: %s", error->message);
    *exit_status = 1;
    return TRUE;
  }

  g_application_activate(application);
  *exit_status = 0;

  return TRUE;
}

// Implements GApplication::startup.
static void my_application_startup(GApplication* application) {
  // MyApplication* self = MY_APPLICATION(object);

  // Perform any actions required at application startup.

  G_APPLICATION_CLASS(my_application_parent_class)->startup(application);
}

// Implements GApplication::shutdown.
static void my_application_shutdown(GApplication* application) {
  MyApplication* self = MY_APPLICATION(application);

  my_application_set_wakelock(self, FALSE);
  if (self->wakelock_channel != nullptr) {
    fl_method_channel_set_method_call_handler(self->wakelock_channel, nullptr,
                                              nullptr, nullptr);
    g_clear_object(&self->wakelock_channel);
  }
  self->main_window = nullptr;

  G_APPLICATION_CLASS(my_application_parent_class)->shutdown(application);
}

// Implements GObject::dispose.
static void my_application_dispose(GObject* object) {
  MyApplication* self = MY_APPLICATION(object);
  if (self->wakelock_channel != nullptr) {
    fl_method_channel_set_method_call_handler(self->wakelock_channel, nullptr,
                                              nullptr, nullptr);
    g_clear_object(&self->wakelock_channel);
  }
  self->main_window = nullptr;
  g_clear_pointer(&self->dart_entrypoint_arguments, g_strfreev);
  G_OBJECT_CLASS(my_application_parent_class)->dispose(object);
}

static void my_application_class_init(MyApplicationClass* klass) {
  G_APPLICATION_CLASS(klass)->activate = my_application_activate;
  G_APPLICATION_CLASS(klass)->local_command_line =
      my_application_local_command_line;
  G_APPLICATION_CLASS(klass)->startup = my_application_startup;
  G_APPLICATION_CLASS(klass)->shutdown = my_application_shutdown;
  G_OBJECT_CLASS(klass)->dispose = my_application_dispose;
}

static void my_application_init(MyApplication* self) {
  self->main_window = nullptr;
  self->wakelock_channel = nullptr;
  self->wakelock_cookie = 0;
  self->wakelock_desired = FALSE;
}

MyApplication* my_application_new() {
  // Set the program name to the application ID, which helps various systems
  // like GTK and desktop environments map this running application to its
  // corresponding .desktop file. This ensures better integration by allowing
  // the application to be recognized beyond its binary name.
  g_set_prgname(APPLICATION_ID);

  return MY_APPLICATION(g_object_new(my_application_get_type(),
                                     "application-id", APPLICATION_ID, "flags",
                                     G_APPLICATION_NON_UNIQUE, nullptr));
}
