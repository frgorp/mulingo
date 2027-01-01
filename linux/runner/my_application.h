#ifndef FLUTTER_MY_APPLICATION_H_
#define FLUTTER_MY_APPLICATION_H_

#include <gtk/gtk.h>

G_DECLARE_FINAL_TYPE(MyApplication,
                     my_application,
                     MY,
                     APPLICATION,
                     GtkApplication)

/**
 * my_application_new:
 *
 * Creates a new Flutter-based application.
 *
 * Returns: a new #MyApplication.
 */
MyApplication* my_application_new();

/**
 * my_application_set_wakelock:
 * @self: a #MyApplication.
 * @enabled: whether to inhibit display idle sleep.
 *
 * Acquires or releases the GTK idle inhibitor for this application.
 */
void my_application_set_wakelock(MyApplication* self, gboolean enabled);

#endif  // FLUTTER_MY_APPLICATION_H_
