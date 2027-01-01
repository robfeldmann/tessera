# ``TesseraLocales``

@Metadata {
    @PageImage(purpose: icon, source: "locales-icon", alt: "Parrot icon.")
    @PageImage(purpose: card, source: "locales-card", alt: "Mosaic of a blue and gold parrot on a branch.")
    @PageColor(orange)
}

The names of months and days, the order of dates, and the marks in numbers in the person's language, and the day of a `Date`, from Foundation.

## Overview

Tessera draws dates and numbers the English way until a program sets its `Wording`. This module fills in the part of it about them for a `Locale`: the names, the patterns and the day a week starts on, and the marks before the decimals and between the thousands, as in the German `1.234,5`. It is a product of its own, added beside `Tessera`, so a program that does not need it does not take on Foundation's language data.

Find out the person's locale once, as the program starts. On Apple platforms Foundation knows it. On Linux and Windows it does not, and the variables `LC_ALL`, `LC_TIME` and `LANG` name it:

@Snippet(path: "tessera/Snippets/TesseraLocales/DateWords", slice: "locale")

Then fill in the words, and go on changing them. Foundation has no placeholders or key legends, so those are the program's to translate:

@Snippet(path: "tessera/Snippets/TesseraLocales/DateWords", slice: "words")

Set them on the root of the program, as any other wording:

@Snippet(path: "tessera/Snippets/TesseraLocales/DateWords", slice: "view")

Here `Months` lists the names, for the locale `fr_FR`:

![The twelve months in French, one to a row, from janvier to décembre.](months)

Dates are always Gregorian, and dates and numbers have the digits 0 to 9. The first day of the week and the number format a person chose in the settings of macOS go before those of the language. Where a language puts a space between thousands, it is a no-break space of one cell, so a number keeps its width and never breaks over two lines. In a language Foundation does not know, the names, patterns and marks stay as they were and only the first day of the week is set. Another version of a system can have other names, so a test that compares screens sets its words itself.

### Turn a date into a day

A date picker chooses a `CalendarDay`, which has no time and no time zone. Make one from a `Date`, such as the present moment, and a `Date` from the day a person chose, which is the moment that day begins:

@Snippet(path: "tessera/Snippets/TesseraLocales/DateWords", slice: "day")

Both take the person's time zone unless you name another with `in:`.

## Topics

### Words

- ``TesseraCore/Wording/locale(_:)``

### Days

- ``TesseraWidgets/CalendarDay/init(_:in:)``
