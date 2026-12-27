/// A page about tide pools that holds everything `Md` draws, a group under each heading.
enum TidePools {
  // The Swift shown prints.
  // swiftlint:disable no_print
  static let source = #"""
    # Tide pools

    A short guide to the shore, and one of everything a Markdown page can show.

    ## Inline text

    A pool is **worth a look**, *even a small one*, and ***now and then*** it holds a \#
    crab. Go at ~~high~~ low tide. Note what you see in `pools.txt`, and read the \#
    [shore code](https://example.org/shore) first. Tide tables are at \#
    https://example.org/tides today.

    A hard break ends this line,\
    and the next starts here.

    Escaped, \*these stars\* and \`these ticks\` stay as typed.

    ## Headings

    ### Rocks

    #### Ledges

    ##### Cracks

    ###### Under a pebble

    ## Lists

    - A bucket
    - A hand lens
    - Shoes that grip

    98. Watch the sea.
    99. Kneel down slowly.
    100. Lift one stone, then put it back.

    - Animals
      - with shells
        - that cling
          - limpets, which grip so hard that a wave cannot move them and go home to \#
    the same spot on the rock
    - Weeds

    - [x] Read the tide table
    - [ ] Pack a towel

    ## Quotes and callouts

    > The sea goes out twice a day.
    >
    > It always comes back.
    >
    > > Sooner than you think.

    > [!NOTE]
    > Pools are warmest in the afternoon.

    > [!TIP]
    > Sit still for a minute. Things start to move.

    > [!IMPORTANT]
    > Know when the tide turns.

    > [!WARNING]
    > Wet weed is slippery. Before you step on it:
    >
    > - test it with one foot
    > - keep a hand free
    >
    > ```sh
    > tides --next low
    > ```

    > [!CAUTION]
    > Never turn your back on the waves.

    ## Code

    ```swift
    // Minutes left before the water is back.
    func minutesLeft(until turn: Int, now: Int) -> Int {
      print("Turn at \(turn)")
      return max(turn - now, 0)
    }
    ```

    ```sh
    cd ~/shore
    grep crab pools.txt | wc -l
    ```

    ```diff
    - crabs: 3
    + crabs: 4
    ```

    A line too long for the page moves sideways:

    ```text
    07:10 low water, calm: two shore crabs, one blenny, nine limpets, a beadlet \#
    anemone and a starfish under the flat stone
    ```

    ## Tables

    | Animal    |    Where     | Seen |
    | --------- | :----------: | ---: |
    | **Crab**  | under stones |    4 |
    | *Limpet*  |   on rock    |   27 |
    | `blenny`  |   in weed    |    1 |

    | Pool  | Depth | Water | Weed  | Snails | Risk   |
    | ----- | ----: | ----- | ----- | -----: | ------ |
    | North |  0.4m | clear | wrack |     12 | low    |
    | Ledge |  0.1m | warm  | none  |      3 | medium |
    | Gully |  1.2m | murky | kelp  |     30 | high   |

    ## And the rest

    ![A starfish on a wet rock](starfish.png)

    ---

    Press <kbd>q</kbd> to go home.

    <details>
    <summary>Packing list</summary>
    </details>

    The height halfway between two tides is $m = (h + l) / 2$, and the rise in the \#
    third hour is:

    $$
    r_3 = \frac{3}{12} (h - l)
    $$

    ## Awkward things

    ### A heading that runs on much longer than any heading should, so that it has to wrap

    A very long word, Llanfairpwllgwyngyllgogerychwyrndrobwllllantysiliogogogoch, has \#
    to break somewhere, and so does a long address: \#
    <https://example.org/shore/pools/north/ledge/survey?season=summer&year=all>. So \#
    does `pools.filter { $0.depth > 0.5 && $0.snails > 10 }.map(\.name).sorted()`.

    That is the whole shore. Mind the tide.
    """#
  // swiftlint:enable no_print
}
