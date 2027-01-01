import Tessera

/// What the `text` demo writes on its cards: the letters a small rover sends home from Mars.
struct Postcard: Sendable {
  struct Crew: Sendable {
    var name: String
    var job: String
  }

  static let all = [
    Self(
      greeting: "Dear Ada,",
      letter: [
        "Today I rolled ", TextSpan("212", tokens: [.number]),
        " meters and fell over only ", TextSpan("twice", tokens: [.strong]),
        ". The dust is ", TextSpan("thick", tokens: [.warning]),
        ", my left wheel squeaks, and I found a stone shaped ",
        TextSpan("exactly", tokens: [.emphasis]), " like a duck.\n\nI named it ",
        TextSpan("Rock 9", tokens: [.deleted]), " ",
        TextSpan("Gerald", tokens: [.inserted]),
        ". We are very happy together. His portrait is in ",
        TextSpan("~/mars/gerald.png", tokens: [.path]), ", with ",
        TextSpan("340", tokens: [.number]), " more.",
      ],
      note: [
        "I rolled ", TextSpan("212", tokens: [.number]), " meters, fell over ",
        TextSpan("twice", tokens: [.strong]), ", and found a stone shaped ",
        TextSpan("exactly", tokens: [.emphasis]), " like a duck. I named it ",
        TextSpan("Rock 9", tokens: [.deleted]), " ",
        TextSpan("Gerald", tokens: [.inserted]),
        ".",
      ],
      stamp: .rocket, sol: "sol 41",
      address: [
        "Ada Okonkwo", "Greenhouse 4, second shelf on the left", "Reykjavík, Earth",
      ]
    ),
    Self(
      greeting: "Hello, everyone!",
      letter: [
        "Gerald asks about you ", TextSpan("all the time", tokens: [.emphasis]),
        ". I told him who does what, and he was ", TextSpan("very", tokens: [.strong]),
        " quiet, so I think he is impressed:",
      ],
      note: [
        "Gerald asks who does ", TextSpan("what", tokens: [.emphasis]), ". I told him:",
      ],
      crew: [
        Crew(name: "佐藤 さくら", job: "wheels"),
        Crew(name: "김민준", job: "weather"),
        Crew(name: "Nguyễn Thị Ánh", job: "radio"),
        Crew(name: "Zoë Brontë", job: "ducks"),
        Crew(name: "👩🏽‍🚀 Ada", job: "watering"),
      ],
      stamp: .users, sol: "sol 57",
      address: [
        "Everyone", "The long table by the coffee machine, floor 2", "Reykjavík, Earth",
      ]
    ),
    Self(
      greeting: "Dear Ada,",
      letter: [
        "There is a ", TextSpan("dust storm", tokens: [.warning]),
        ", so I can only beep today:\n\n",
        TextSpan(String(repeating: "beep", count: 24), tokens: [.code]),
        "\n\nThat means ", TextSpan("I miss you", tokens: [.strong]),
        ". The last beep is from Gerald.",
      ],
      note: [
        "Storm. I can only beep: ",
        TextSpan(String(repeating: "beep", count: 12), tokens: [.code]),
        ". That means ", TextSpan("I miss you", tokens: [.strong]), ".",
      ],
      stamp: .wave, sol: "sol 63",
      address: [
        "Ada Okonkwo", "Greenhouse 4, second shelf on the left", "Reykjavík, Earth",
      ]
    ),
  ]

  var greeting: String
  var letter: [TextSpan]
  /// The letter for a card too low for the long one.
  var note: [TextSpan]
  var crew: [Crew] = []
  var stamp: IconName
  var sol: String
  var address: [String]
}
