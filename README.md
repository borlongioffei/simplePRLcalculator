<p align="center">
  <img src="icons/simple-prl-calculator-128.png" alt="A simple PRL calculator icon" width="128">
</p>

<h1 align="center">A simple PRL calculator</h1>

<p align="center"><em>Ruby shines, pressure speaks: from fluorescence to gigapascals in one click.</em></p>

<p align="center">
  <img src="https://img.shields.io/badge/license-GPLv3-blue.svg" alt="License: GPL v3">
  <img src="https://img.shields.io/badge/language-C-lightgrey.svg" alt="Language: C">
  <img src="https://img.shields.io/badge/GUI-GTK%203-green.svg" alt="GUI: GTK 3">
  <img src="https://img.shields.io/badge/platform-Debian%20%2F%20Linux-red.svg" alt="Platform: Debian / Linux">
</p>

A tiny desktop program that converts the measured **ruby R1 fluorescence wavelength** and the
**temperature** into the **pressure** (in GPa) inside a diamond anvil cell (the *ruby
luminescence*, or **PRL**, pressure scale).

<p align="center">
  <img src="docs/screenshot.png" alt="Screenshot of A simple PRL calculator" width="361">
</p>

## Features

- Two inputs (ruby R1 wavelength and temperature) and one button: **Calcola P** (Italian for "Calculate P").
- Wavelength in **nm** or **Å**, temperature in **°C** or **K**. Switching the unit converts the value already typed in the box.
- Press **Enter** in either box instead of clicking the button.
- Decimal point or comma both accepted (`694.28` or `694,28`), whatever the system language.
- Clear error message for empty or invalid input.
- Single small C file, only dependency is GTK 3.

## Quick start (Debian / Ubuntu)

Copy the commands below into a terminal, one block after the other.

**1. Install what is needed to compile (once)**

```bash
sudo apt update
sudo apt install git build-essential pkg-config libgtk-3-dev
```

**2. Download the program**

```bash
git clone https://github.com/borlongioffei/simplePRLcalculator.git
cd simplePRLcalculator
```

**3. Compile**

```bash
make
```

This creates the executable `prl_calculator` in the same folder.

**4. Run**

```bash
./prl_calculator
```

### Optional: install it so it appears in your application menu

```bash
sudo make install
```

You can now start it from the menu ("A simple PRL calculator") or by typing `simple-prl-calculator`.
To remove it again: `sudo make uninstall`.

### Compile without `make`

```bash
gcc -O2 -Wall -Wextra prl_calculator.c -o prl_calculator $(pkg-config --cflags --libs gtk+-3.0) -lm
```

## How to use it

1. Type the measured **ruby R1 wavelength** in the *Lambda ruby* box and choose **nm** or **Å**.
   The ambient-pressure reference is 694.28 nm.
2. Type the **temperature** of the sample in the *Temperature* box and choose **°C** or **K**.
3. Click **Calcola P** (or press **Enter**).
4. The pressure appears in the bottom-left corner, for example `Pressure = 16.06 GPa`.

If you change nm ↔ Å or °C ↔ K *after* typing a value, the number in the box is converted for you,
so you never have to calculate the conversion by hand.

## Scientific background

The pressure is obtained from the red shift of the ruby R1 line, corrected for the temperature of
the sample. With λ in nm, T in °C and ΔT = T − 22.8 °C:

**Temperature below 23 °C**

```
ΔλT = 0.00664·ΔT + 6.76·10⁻⁶·ΔT² − 2.33·10⁻⁸·ΔT³          (nm)
P   = (1904 / 9.5) · [ ((λ − λ0 − ΔλT) / λ0 + 1)^9.5 − 1 ]    (GPa)
```

**Temperature of 23 °C or above**

```
ΔλT = 0.00739·ΔT − 2.6·10⁻⁶·ΔT² + 8.3·10⁻⁹·ΔT³             (nm)
P   = (λ0 / 7.665 / 0.365) · [ ((λ − ΔλT) / λ0)^7.665 − 1 ]   (GPa)
```

with λ0 = 694.28 nm, the R1 wavelength at ambient pressure.

> The two branches are different calibrations and are not perfectly continuous at 23 °C
> (the jump is about 0.1 GPa near 16 GPa and about 1 GPa near 47 GPa).

### References

1. H. K. Mao, J. Xu, P. M. Bell, *Calibration of the ruby pressure gauge to 800 kbar under
   quasi-hydrostatic conditions*, J. Geophys. Res. **91**, 4673 (1986): the power-law form with exponent 7.665.
2. F. Datchi, A. Dewaele, P. Loubeyre, R. Letoullec, Y. Le Godec, B. Canny,
   *Optical pressure sensors for high-pressure–high-temperature studies in a diamond anvil cell*,
   High Pressure Research **27**, 447 (2007): the exponent 9.5 form and the temperature shift of the R1 line.
3. For the temperature dependence of the R1 line see also: D. D. Ragan, R. Gustavsen, D. Schiferl,
   *Calibration of the ruby R1 and R2 fluorescence shifts as a function of temperature from 0 to 600 K*,
   J. Appl. Phys. **72**, 5539 (1992).

## License

This program is free software, released under the **GNU General Public License v3.0**.
You can redistribute it and/or modify it under the terms of the GPL as published by the Free
Software Foundation, either version 3 of the License, or (at your option) any later version.
It is distributed **without any warranty**. See the [LICENSE](LICENSE) file for the full text.

## About

This software is developed by **[Samuele Fanetti](https://lens.unifi.it/aboutus/profile/samuele-fanetti)**
from the **[High Pressure Chemistry and Physics](https://lens.unifi.it/research/photonic-materials/-/high-pressure-chemistry-and-physics)**
group at **LENS - European Laboratory for Non-Linear Spectroscopy**.
