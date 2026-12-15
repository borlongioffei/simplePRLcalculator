# A simple PRL calculator - Makefile
CC      ?= gcc
CFLAGS  ?= -O2 -Wall -Wextra
GTK     := $(shell pkg-config --cflags --libs gtk+-3.0)
PREFIX  ?= /usr/local

all: prl_calculator

prl_calculator: prl_calculator.c
	$(CC) $(CFLAGS) $< -o $@ $(GTK) -lm

install: prl_calculator
	install -Dm755 prl_calculator $(DESTDIR)$(PREFIX)/bin/simple-prl-calculator
	install -Dm644 icons/simple-prl-calculator.svg $(DESTDIR)$(PREFIX)/share/icons/hicolor/scalable/apps/simple-prl-calculator.svg
	install -Dm644 icons/simple-prl-calculator-256.png $(DESTDIR)$(PREFIX)/share/icons/hicolor/256x256/apps/simple-prl-calculator.png
	install -Dm644 simple-prl-calculator.desktop $(DESTDIR)$(PREFIX)/share/applications/simple-prl-calculator.desktop
	-gtk-update-icon-cache -q -t $(DESTDIR)$(PREFIX)/share/icons/hicolor 2>/dev/null

uninstall:
	rm -f $(DESTDIR)$(PREFIX)/bin/simple-prl-calculator \
	      $(DESTDIR)$(PREFIX)/share/icons/hicolor/scalable/apps/simple-prl-calculator.svg \
	      $(DESTDIR)$(PREFIX)/share/icons/hicolor/256x256/apps/simple-prl-calculator.png \
	      $(DESTDIR)$(PREFIX)/share/applications/simple-prl-calculator.desktop

clean:
	rm -f prl_calculator

.PHONY: all install uninstall clean
