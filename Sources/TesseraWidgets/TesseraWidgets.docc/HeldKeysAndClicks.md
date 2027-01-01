# Held keys and double clicks

What one press does when the key stays down, or the click goes on.

## Overview

A press that chooses, opens, or does something does it once, whatever takes the place of what it acted on: the rest of a multiple click presses nothing more there, and neither do the repeats of a held key. A slower second click is a new one. In a list, a tree, a table, a search panel or a radio group, a click of a multiple click that slips one cell along the row is still part of it; on an attachment's button, a click on another cell is a new one.

A held key has one limit. A repeat that arrives as a plain press cannot be told from a second press until another follows it closely. The main Enter, Tab, and Backspace arrive that way in most terminals, those with the kitty keyboard protocol included, and every key does in a terminal without the protocol. So a held Enter can act a second time once the keyboard's repeat delay has passed, and not again after that while it repeats at the usual rate.

A program that must not act twice asks first, or makes the second action harmless: a question that Enter opened can be answered by the same held Enter.
