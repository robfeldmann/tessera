# ``TesseraTern``

@Metadata {
    @PageImage(purpose: icon, source: "tern-icon", alt: "Tern icon.")
    @PageImage(purpose: card, source: "tern-card", alt: "Mosaic of a tern flying over water.")
    @PageColor(purple)
}

Sends a Tessera application to a terminal that speaks the Tern Surface Protocol (TSP).

## Overview

A Tern terminal draws the kinds itself. This module walks an application's described tree, lowers each described view to the wire node of its kind, and sends the regions through swift-tern-sdk's `TernCore`, which derives every node's id and sends the minimal frame between two views. A view with no wire form is laid out and rendered by Tessera at the surface's width and sent as a `rows` node of ANSI lines. Events the terminal reports come back as described events, delivered to the node that held the event's id in the last frame sent.

Nothing else in Tessera imports this module yet, and its API is `package`: only the package's own tests drive it.
