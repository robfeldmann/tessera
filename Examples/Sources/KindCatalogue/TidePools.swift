/// A page about tide pools that holds everything `MarkdownView` draws, a group under each heading.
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

    Escaped, \*these stars\* and \`these ticks\` stay as typed. Notes &copy; the \#
    shore club, &frac12; price to members.

    Write to shore@example.org, or see [the tide table][tides]. A link with no words \#
    shows its address, [](https://example.org/map), and one with no address is only its \#
    words: [the old jetty]().

    Look for the ![red flag](flag.png) by the steps, and the \#
    [![shore code badge](badge.png)](https://example.org/shore) on the gate.

    [tides]: https://example.org/tides/table

    ## Headings

    ### Rocks

    #### Ledges

    ##### Cracks

    ###### Under a pebble

    ## Lists

    - A bucket
    - A hand lens
    - A notebook

      Write in pencil. Ink runs on a wet page.

      ```text
      north pool: 4 crabs
      ```

      | Sign | Means |
      | ---- | ----- |
      | `+`  | new   |

    98. Watch the sea.
    99. Kneel down slowly.
    100. Lift one stone, then put it back.

    - Animals
      - with shells
        - that cling
          - limpets, which grip so hard that a wave cannot move them and go home to \#
    the same spot on the rock
    - Weeds

    Before you go:

    - [x] Read the tide table
    - [ ] Pack a towel

    On the way down:

    1. [x] Tell someone where you are
    2. [ ] Find the way back up

    Room for your own finds:

    1.
    2.

    ## Quotes and callouts

    > ### An old saying
    >
    > The sea goes out twice a day.
    >
    > It always comes back.
    >
    > > Sooner than you think.

    > [!NOTE]
    > Pools are warmest in the afternoon.

    > [!TIP]
    > Sit still for a minute. Things start to move.
    >
    > | Minute | What stirs |
    > | -----: | ---------- |
    > |      1 | shrimps    |
    > |      5 | crabs      |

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

    A fence may name no language, or be made of tildes:

    ```
    low water 07:10
    ```

    ~~~
    low water 19:35
    ~~~

    Four spaces make code with no fence at all:

        high water 13:20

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
    | Whelk     |   on rock    |

    | Pool  | Depth | Water | Weed  | Snails | Risk   |
    | ----- | ----: | ----- | ----- | -----: | ------ |
    | North |  0.4m | clear | wrack |     12 | low    |
    | Ledge |  0.1m | warm  | none  |      3 | medium |
    | Gully |  1.2m | murky | kelp  |     30 | high   |

    A column of long notes wraps inside its cells:

    | Creature | How to find it |
    | -------- | -------------- |
    | Anemone  | Look under ledges for a dark red blob that opens into a flower once \#
    the water \#
    covers it again, and do not poke it. |
    | Starfish | Lift a flat stone near the low water line, look, and put it \#
    back the way it \#
    lay. |

    ## And the rest

    ![A starfish on a wet rock](starfish.png)

    ---

    Press <kbd>q</kbd> to go home.

    <!-- checked at low water -->

    <details>
    <summary>Packing list</summary>
    </details>

    The height halfway between two tides is $m = (h + l) / 2$, and the rise in the \#
    third hour is:

    $$
    r_3 = \frac{3}{12} (h - l)
    $$

    In the first hour it is \(r_1 = r_3 / 3\), and in the second:

    \[
    r_2 = 2 r_1
    \]

    ## Awkward things

    ### A heading that runs on much longer than any heading should, so that it has to wrap

    A very long file name, \#
    shore_survey_north_ledge_and_gully_pools_summer_morning_low_water_second_revision, \#
    has to break somewhere, and so does a long address: \#
    <https://example.org/shore/pools/north/ledge/survey?season=summer&year=all>. So \#
    does `pools.filter { $0.depth > 0.5 && $0.snails > 10 }.map(\.name).sorted()`.

    That is the whole shore. Mind the tide. Tonight's log is still open:

    ```text
    19:40 high water
    """#
  // swiftlint:enable no_print
}
