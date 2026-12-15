/* A simple PRL calculator
 * Ruby photoluminescence (PRL) pressure calculator - GTK3 version.
 *
 * Copyright (C) 2026 Samuele Fanetti
 *   High Pressure Chemistry and Physics group,
 *   LENS - European Laboratory for Non-Linear Spectroscopy
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program.  If not, see <https://www.gnu.org/licenses/>.
 *
 * Build:  make        (see README.md)
 */

#include <gtk/gtk.h>
#include <math.h>
#include <string.h>

/* G_APPLICATION_FLAGS_NONE is deprecated since GLib 2.74 */
#if GLIB_CHECK_VERSION(2, 74, 0)
#define APP_FLAGS_NONE G_APPLICATION_DEFAULT_FLAGS
#else
#define APP_FLAGS_NONE G_APPLICATION_FLAGS_NONE
#endif

#define LAMBDA0          694.28   /* nm, ruby R1 line at ambient pressure */
#define KELVIN_OFFSET    273.15
#define ANGSTROM_PER_NM  10.0
#define T_REF            22.8     /* deg C, reference of the T-correction */
#define T_SWITCH         23.0     /* deg C, low-T / high-T formula switch */

typedef struct {
    GtkWidget *window;
    GtkWidget *lambda_entry, *temp_entry, *result_label;
    GtkWidget *rb_nm, *rb_ang, *rb_c, *rb_k;
    int last_len;    /* 0 = nm, 1 = Angstrom */
    int last_temp;   /* 0 = deg C, 1 = K     */
    gboolean busy;   /* guard against recursive "toggled" signals */
} App;

/* ---------- physics ----------
 * Low-T branch  (T < 23 C): P = A/B [ ((dL - dLT)/L0 + 1)^B - 1 ], A = 1904 GPa, B = 9.5
 *   with the ruby R1 temperature shift dLT = 0.00664 dT + 6.76e-6 dT^2 - 2.33e-8 dT^3
 *   (Datchi et al., High Press. Res. 27, 447 (2007) - see README.md, "Scientific background").
 * High-T branch (T >= 23 C): Mao-type power law with exponent 7.665
 *   (Mao et al., J. Geophys. Res. 91, 4673 (1986) - see README.md).
 * The formulas are exactly those of the original Python script. */

static double pressure_gpa(double lambda_nm, double temp_c)
{
    double dt = temp_c - T_REF;

    if (temp_c < T_SWITCH) {
        double shift = 0.00664 * dt + 6.76e-6 * dt * dt - 2.33e-8 * dt * dt * dt;
        double x = (lambda_nm - LAMBDA0 - shift) / LAMBDA0 + 1.0;
        return 1904.0 / 9.5 * (pow(x, 9.5) - 1.0);
    } else {
        double corr = 0.00739 * dt - 2.6e-6 * dt * dt + 8.3e-9 * dt * dt * dt;
        double x = (lambda_nm - corr) / LAMBDA0;
        return LAMBDA0 / 7.665 / 0.365 * (pow(x, 7.665) - 1.0);
    }
}

/* ---------- helpers ---------- */

static void show_error(App *app, const char *msg)
{
    GtkWidget *dlg = gtk_message_dialog_new(GTK_WINDOW(app->window),
                                            GTK_DIALOG_MODAL,
                                            GTK_MESSAGE_ERROR,
                                            GTK_BUTTONS_OK, "%s", msg);
    gtk_window_set_title(GTK_WINDOW(dlg), "Input error");
    gtk_dialog_run(GTK_DIALOG(dlg));
    gtk_widget_destroy(dlg);
}

/* Parse an entry as a double; accepts both "694.28" and "694,28",
 * independent of the system locale. Returns FALSE on invalid input. */
static gboolean parse_entry(GtkWidget *entry, double *out)
{
    char *text = g_strstrip(g_strdup(gtk_entry_get_text(GTK_ENTRY(entry))));
    char *end = NULL;
    gboolean ok = FALSE;

    for (char *p = text; *p; p++)
        if (*p == ',') *p = '.';

    if (*text) {
        double v = g_ascii_strtod(text, &end);
        if (end && *end == '\0' && isfinite(v)) {
            *out = v;
            ok = TRUE;
        }
    }
    g_free(text);
    return ok;
}

static void set_entry_number(GtkWidget *entry, double v, const char *fmt)
{
    char buf[G_ASCII_DTOSTR_BUF_SIZE];
    g_ascii_formatd(buf, sizeof buf, fmt, v);
    gtk_entry_set_text(GTK_ENTRY(entry), buf);
}

/* ---------- callbacks ---------- */

static void on_calculate(GtkWidget *w, App *app)
{
    (void)w;
    double lambda_nm, temp_c;

    if (!parse_entry(app->lambda_entry, &lambda_nm)) {
        show_error(app, "Invalid value for Lambda ruby.");
        return;
    }
    if (!parse_entry(app->temp_entry, &temp_c)) {
        show_error(app, "Invalid value for Temperature.");
        return;
    }

    if (app->last_len)  lambda_nm /= ANGSTROM_PER_NM;
    if (app->last_temp) temp_c    -= KELVIN_OFFSET;

    double p = pressure_gpa(lambda_nm, temp_c);
    if (!isfinite(p)) {
        show_error(app, "These values give no valid pressure.");
        return;
    }

    char num[G_ASCII_DTOSTR_BUF_SIZE];
    g_ascii_formatd(num, sizeof num, "%.2f", p);
    char *txt = g_strdup_printf("Pressure = %s GPa", num);
    gtk_label_set_text(GTK_LABEL(app->result_label), txt);
    g_free(txt);
}

static void on_temp_toggled(GtkToggleButton *b, App *app)
{
    if (app->busy || !gtk_toggle_button_get_active(b))
        return;

    int now = (GTK_WIDGET(b) == app->rb_k) ? 1 : 0;
    double v;

    if (!parse_entry(app->temp_entry, &v)) {
        app->busy = TRUE;   /* revert radio without re-triggering */
        gtk_toggle_button_set_active(GTK_TOGGLE_BUTTON(
            app->last_temp ? app->rb_k : app->rb_c), TRUE);
        app->busy = FALSE;
        show_error(app, "Invalid value for Temperature.");
        return;
    }
    v += now ? KELVIN_OFFSET : -KELVIN_OFFSET;
    set_entry_number(app->temp_entry, v, "%.2f");
    app->last_temp = now;
}

static void on_len_toggled(GtkToggleButton *b, App *app)
{
    if (app->busy || !gtk_toggle_button_get_active(b))
        return;

    int now = (GTK_WIDGET(b) == app->rb_ang) ? 1 : 0;
    double v;

    if (!parse_entry(app->lambda_entry, &v)) {
        app->busy = TRUE;
        gtk_toggle_button_set_active(GTK_TOGGLE_BUTTON(
            app->last_len ? app->rb_ang : app->rb_nm), TRUE);
        app->busy = FALSE;
        show_error(app, "Invalid value for Lambda ruby.");
        return;
    }
    v *= now ? ANGSTROM_PER_NM : 1.0 / ANGSTROM_PER_NM;
    set_entry_number(app->lambda_entry, v, "%.3f");
    app->last_len = now;
}

/* ---------- UI ---------- */

/* Use the installed icon if there is one, otherwise the PNG in ./icons
 * (next to the executable), so the icon also shows when run from the folder. */
static void set_window_icon(GtkWindow *win)
{
    if (gtk_icon_theme_has_icon(gtk_icon_theme_get_default(),
                                "simple-prl-calculator")) {
        gtk_window_set_icon_name(win, "simple-prl-calculator");
        return;
    }
    char *exe = g_file_read_link("/proc/self/exe", NULL);
    if (!exe) return;
    char *dir  = g_path_get_dirname(exe);
    char *path = g_build_filename(dir, "icons", "simple-prl-calculator-128.png", NULL);
    gtk_window_set_icon_from_file(win, path, NULL);
    g_free(path); g_free(dir); g_free(exe);
}

static GtkWidget *make_entry(const char *initial)
{
    GtkWidget *e = gtk_entry_new();
    gtk_entry_set_width_chars(GTK_ENTRY(e), 12);
    gtk_entry_set_text(GTK_ENTRY(e), initial);
    return e;
}

static void activate(GtkApplication *gapp, gpointer data)
{
    App *app = data;

    app->window = gtk_application_window_new(gapp);
    gtk_window_set_title(GTK_WINDOW(app->window),
                         "A simple PRL calculator");
    gtk_window_set_resizable(GTK_WINDOW(app->window), FALSE);
    set_window_icon(GTK_WINDOW(app->window));

    GtkWidget *grid = gtk_grid_new();
    gtk_grid_set_row_spacing(GTK_GRID(grid), 12);
    gtk_grid_set_column_spacing(GTK_GRID(grid), 12);
    gtk_container_set_border_width(GTK_CONTAINER(grid), 16);
    gtk_container_add(GTK_CONTAINER(app->window), grid);

    /* Row 0: wavelength */
    GtkWidget *l1 = gtk_label_new("Lambda ruby");
    gtk_widget_set_halign(l1, GTK_ALIGN_START);
    app->lambda_entry = make_entry("694.28");
    app->rb_nm  = gtk_radio_button_new_with_label(NULL, "nm");
    app->rb_ang = gtk_radio_button_new_with_label_from_widget(
                      GTK_RADIO_BUTTON(app->rb_nm), "Å");
    gtk_grid_attach(GTK_GRID(grid), l1,                0, 0, 1, 1);
    gtk_grid_attach(GTK_GRID(grid), app->lambda_entry, 1, 0, 1, 1);
    gtk_grid_attach(GTK_GRID(grid), app->rb_nm,        2, 0, 1, 1);
    gtk_grid_attach(GTK_GRID(grid), app->rb_ang,       3, 0, 1, 1);

    /* Row 1: temperature */
    GtkWidget *l2 = gtk_label_new("Temperature");
    gtk_widget_set_halign(l2, GTK_ALIGN_START);
    app->temp_entry = make_entry("25.0");
    app->rb_c = gtk_radio_button_new_with_label(NULL, "°C");
    app->rb_k = gtk_radio_button_new_with_label_from_widget(
                    GTK_RADIO_BUTTON(app->rb_c), "K");
    gtk_grid_attach(GTK_GRID(grid), l2,               0, 1, 1, 1);
    gtk_grid_attach(GTK_GRID(grid), app->temp_entry,  1, 1, 1, 1);
    gtk_grid_attach(GTK_GRID(grid), app->rb_c,        2, 1, 1, 1);
    gtk_grid_attach(GTK_GRID(grid), app->rb_k,        3, 1, 1, 1);

    /* Row 2: result + button */
    app->result_label = gtk_label_new("Pressure = — GPa");
    gtk_widget_set_halign(app->result_label, GTK_ALIGN_START);
    GtkWidget *btn = gtk_button_new_with_label("Calcola P");
    gtk_grid_attach(GTK_GRID(grid), app->result_label, 0, 2, 2, 1);
    gtk_grid_attach(GTK_GRID(grid), btn,               2, 2, 2, 1);

    /* Signals */
    g_signal_connect(btn, "clicked", G_CALLBACK(on_calculate), app);
    g_signal_connect(app->lambda_entry, "activate", G_CALLBACK(on_calculate), app);
    g_signal_connect(app->temp_entry,   "activate", G_CALLBACK(on_calculate), app);
    g_signal_connect(app->rb_nm,  "toggled", G_CALLBACK(on_len_toggled),  app);
    g_signal_connect(app->rb_ang, "toggled", G_CALLBACK(on_len_toggled),  app);
    g_signal_connect(app->rb_c,   "toggled", G_CALLBACK(on_temp_toggled), app);
    g_signal_connect(app->rb_k,   "toggled", G_CALLBACK(on_temp_toggled), app);

    gtk_widget_show_all(app->window);
}

int main(int argc, char **argv)
{
    App app;
    memset(&app, 0, sizeof app);

    GtkApplication *gapp = gtk_application_new("it.lens.simpleprlcalculator",
                                               APP_FLAGS_NONE);
    g_signal_connect(gapp, "activate", G_CALLBACK(activate), &app);
    int status = g_application_run(G_APPLICATION(gapp), argc, argv);
    g_object_unref(gapp);
    return status;
}
