import Tessera
@_spi(Kinds) import TesseraWidgets

// The El page's states, with the sample data of the reference's `el` elements module and the
// `el` previews of its preview catalogue.

extension ElPage {
  /// The states of the El page's kind.
  public static var states: [KindState] {
    [
      KindState("el", "tags") { tags() },
      KindState("el", "lists-and-tables") { listsAndTables() },
      KindState("el", "props-step-1") { propsStep1() },
      KindState("el", "form") { form() },
      KindState("el", "checked") { checked(false) },
      KindState("el", "checked-step-1") { checked(true) },
      KindState("el", "preview-tags") { previewTags() },
      KindState("el", "preview-table") { previewTable() },
      KindState("el", "preview-form") { previewForm() },
      KindState("el", "preview-key-and-value-grid") { previewFacts() },
    ]
  }

  /// The El states the kind cannot show yet.
  public static var gaps: [KindGap] {
    [
      KindGap("el", "props", lacks: "the common prop `hidden` and the slot `hovercard`"),
      KindGap(
        "el", "preview-props",
        lacks: "the `input` type `text`, which `ElType` has no case for"),
    ]
  }
}

// MARK: - Tags

extension ElPage {
  /// The section `tags`: one element of each allowed tag.
  @ViewBuilder
  private static func tags() -> some View {
    El("div") {
      El("div", text: "div: a block") {}
      El("div") {
        El("span", text: "span: inline") {}
      }
      El("p", text: "p: a paragraph") {}
      El("section", text: "section") {}.accessibilityLabel("Build section")
      El("header", text: "header") {}
      El("footer", text: "footer") {}
      El("nav", text: "nav") {}
      El("aside", text: "aside") {}
      El("main", text: "main") {}
      El("article", text: "article") {}
      El("figure", text: "figure") {}
      El("blockquote", text: "blockquote") {}
      El("h1", text: "Heading 1") {}
      El("h2", text: "Heading 2") {}
      El("h3", text: "Heading 3") {}
      El("h4", text: "Heading 4") {}
      El("pre", text: "pre  keeps   its spaces") {}
      El("code", text: "code") {}
      El("kbd", text: "kbd") {}
      El("p", text: "Runs: ") {
        El("strong", text: "strong") {}
        El("b", text: " b") {}
        El("em", text: " em") {}
        El("i", text: " i") {}
        El("del", text: " del") {}
        El("mark", text: " mark") {}
      }
      El("hr") {}
    }
    .class("tags")
  }
}

// MARK: - Lists and tables

extension ElPage {
  /// The section `lists and tables`: a list of each kind, a definition list, and a table.
  @ViewBuilder
  private static func listsAndTables() -> some View {
    El("div") {
      El("ul") {
        El("li", text: "build.log") {}
        El("li", text: "test.log") {}
      }
      El("ol") {
        El("li", text: "first step") {}
        El("li", text: "second step") {}
      }
      facts(failingHelp: "Two checks failed")
      El("table") {
        El("thead") {
          El("tr") {
            El("th", text: "Name") {}
            El("th", text: "Size") {}.aria("sort", "descending")
          }
        }
        El("tbody") {
          El("tr") {
            El("td", text: "api-gateway") {}
            El("td", text: "4.2 MB") {}.class("num").data("col", "size")
          }
          El("tr") {
            El("td", text: "spans two columns") {}.colspan(2)
          }
          El("tr") {
            El("td", text: "spans two rows") {}.rowspan(2)
            El("td", text: "row 3") {}
          }
          El("tr") {
            El("td", text: "row 4") {}
          }
        }
      }
      .class("num")
    }
  }

  /// A definition list of two terms, the second's definition in the error tone.
  @ViewBuilder
  private static func facts(failingHelp: String?) -> some View {
    El("dl") {
      El("dt", text: "Branch") {}
      El("dd", text: "main") {}
      El("dt", text: "Status") {}
      if let failingHelp {
        El("dd", text: "failing") {}.tone(.error).help(failingHelp)
      } else {
        El("dd", text: "failing") {}.tone(.error)
      }
    }
    .class("facts")
  }
}

// MARK: - El props

extension ElPage {
  /// The step of the section `el props`: a heading with empty text, and an element whose
  /// attributes changed.
  @ViewBuilder
  private static func propsStep1() -> some View {
    Col(spacing: .sm) {
      El("h3", text: "") {}.class("title")
      El("div", text: "attributes from the allowlist") {}
        .data("count", 4)
        .data("open", false)
        .ariaRole("note")
        .aria("live", "polite")
    }
  }
}

// MARK: - Form

extension ElPage {
  /// The section `form`: radios, checkboxes, a disabled one of each, and three buttons.
  @ViewBuilder
  private static func form() -> some View {
    El("form") {
      El("p", text: "Select a size") {}
      El("div") {
        option("size", "s", "Small", checked: true)
        option("size", "m", "Medium")
        option("size", "l", "Large (sold out)", disabled: true)
      }
      .ariaRole("radiogroup")
      .accessibilityLabel("Size")
      El("div") {
        checkbox("tags", "a", "tag a", checked: true)
        checkbox("tags", "b", "tag b")
      }
      El("label") {
        El(type: .checkbox, name: "notify")
        El("span", text: "Notify me") {}
      }
      El("label") {
        El(type: .checkbox, name: "off").checked().disabled()
        El("span", text: "Disabled, checked") {}
      }
      El(type: .checkbox).checked()
      buttons()
    }
    .class("order")
  }

  /// A label holding a radio of the group `name`, with its text.
  @ViewBuilder
  private static func option(
    _ name: String, _ value: String, _ text: String, checked: Bool = false,
    disabled: Bool = false
  ) -> some View {
    El("label") {
      El(type: .radio, name: name, value: value).checked(checked).disabled(disabled)
      El("span", text: text) {}
    }
    .class("opt")
  }

  /// A label holding a checkbox named `name`, with its text.
  @ViewBuilder
  private static func checkbox(
    _ name: String, _ value: String, _ text: String, checked: Bool = false
  ) -> some View {
    El("label") {
      El(type: .checkbox, name: name, value: value).checked(checked)
      El("span", text: text) {}
    }
  }

  /// The three buttons, whose classes pick their look.
  @ViewBuilder
  private static func buttons() -> some View {
    El("div") {
      El("button", text: "Order") {}.class("primary")
      El("button", text: "Cancel") {}.class("quiet")
      El("button", text: "Delete") {}.class("danger sm")
    }
    .class("actions")
  }
}

// MARK: - Checked

extension ElPage {
  /// The section `checked`: one checkbox in its label, unchecked and then checked.
  @ViewBuilder
  private static func checked(_ isChecked: Bool) -> some View {
    El("label") {
      El(type: .checkbox, name: "notify", value: "on").checked(isChecked)
      El("span", text: "Email the team") {}
    }
    .class("opt")
  }
}

// MARK: - Previews

extension ElPage {
  /// The preview `tags`: every text tag with only its defaults, inside one `div`.
  @ViewBuilder
  private static func previewTags() -> some View {
    El("div") {
      El("h1", text: "Heading 1") {}
      El("h2", text: "Heading 2") {}
      El("h3", text: "Heading 3") {}
      El("h4", text: "Heading 4") {}
      El("p", text: "Runs: ") {
        El("strong", text: "strong") {}
        El("b", text: " b") {}
        El("em", text: " em") {}
        El("i", text: " i") {}
        El("del", text: " del") {}
        El("mark", text: " mark") {}
        El("code", text: " code") {}
        El("kbd", text: " kbd") {}
      }
      El("ul") {
        El("li", text: "disc") {}
        El("li", text: "nested") {
          El("ul") {
            El("li", text: "circle") {}
            El("li", text: "deeper") {
              El("ul") {
                El("li", text: "square") {}
              }
            }
          }
        }
      }
      El("ol") {
        El("li", text: "first") {}
        El("li", text: "second") {}
      }
      El("dl") {
        El("dt", text: "Term") {}
        El("dd", text: "Its indented definition") {}
      }
      El("blockquote", text: "A quote, set in from both sides.") {}
      El("pre", text: "pre  keeps   its spaces\n  and its lines") {}
      El("hr") {}
    }
  }

  /// The preview `table`: a header, a row spanning two columns, and a cell spanning two rows.
  @ViewBuilder
  private static func previewTable() -> some View {
    El("table") {
      El("thead") {
        El("tr") {
          El("th", text: "Name") {}
          El("th", text: "Size") {}
        }
      }
      El("tbody") {
        El("tr") {
          El("td", text: "api-gateway") {}
          El("td", text: "4.2 MB") {}
        }
        El("tr") {
          El("td", text: "spans two columns") {}.colspan(2)
        }
        El("tr") {
          El("td", text: "spans two rows") {}.rowspan(2)
          El("td", text: "row 3") {}
        }
        El("tr") {
          El("td", text: "row 4") {}
        }
      }
    }
    .class("num")
  }

  /// The preview `form`: radios, checkboxes, a disabled one, and three buttons.
  @ViewBuilder
  private static func previewForm() -> some View {
    El("form") {
      El("p", text: "Select a size") {}
      El("div") {
        option("size", "s", "Small", checked: true)
        option("size", "m", "Medium")
        option("size", "l", "Large (sold out)", disabled: true)
      }
      .ariaRole("radiogroup")
      .accessibilityLabel("Size")
      El("div") {
        checkbox("tags", "a", "tag a", checked: true)
        checkbox("tags", "b", "tag b")
      }
      checkbox("notify", "on", "Notify me")
      El("label") {
        El(type: .checkbox, name: "off", value: "on").checked().disabled()
        El("span", text: "Disabled, checked") {}
      }
      buttons()
    }
    .class("order")
  }

  /// The preview `key and value grid`: a definition list as two columns.
  @ViewBuilder
  private static func previewFacts() -> some View {
    facts(failingHelp: nil)
  }
}
