extension KindLowering {
  /// The kinds of the reference's `motion` page, by role.
  package static let motionPage: [String: Self] = [
    "chart": Self(
      kind: "chart",
      props: [
        "caption": .prop("caption"),
        "cols": .prop("cols"),
        "data": .chartData,
        "labels": .prop("labels"),
        "last": .prop("last", fields: ["show": "<show>", "text": "<spans>"]),
        "marks": .prop("marks"),
        "max": .prop("max"),
        "min": .prop("min"),
        "rows": .prop("rows"),
        "controlSize": .prop("size"),
        "summary": .prop("summary"),
        "tips": .prop("tips"),
        "token": .prop("token", names: KindLowering.tokenNames),
        "total": .prop("total"),
        "unit": .prop("unit"),
      ]
    ),
    "elapsed": Self(
      kind: "elapsed",
      props: [
        "age": .prop("age"),
        "format": .prop("format"),
        "stopped": .prop("stopped"),
      ]
    ),
    "gauge": Self(
      kind: "meter",
      props: [
        "label": .prop("label"),
        "marks": .prop("marks"),
        "parts": .prop(
          "parts", names: KindLowering.fieldNames(KindLowering.tokenNames, of: "token")),
        "controlSize": .prop("size"),
        "steps": .prop("steps"),
        "style": .prop("style"),
        "thresholds": .prop("thresholds"),
        "total": .prop("total"),
        "value": .prop("value"),
      ]
    ),
    "progressView": Self(
      kind: "progress",
      props: [
        "label": .prop("label"),
        "value": .prop("value"),
      ]
    ),
    "rate": Self(
      kind: "rate",
      props: [
        "unit": .prop("unit"),
        "value": .prop("value"),
      ],
      absent: AbsentValue(of: "value", text: "–", suffix: "unit")
    ),
    "shimmer": Self(
      kind: "shimmer",
      props: [
        "mode": .prop("mode"),
        "palette": .prop(
          "palette",
          names: KindLowering.fieldNames(
            KindLowering.tokenNames, of: "low", "mid", "high")),
        "text": .textOrSpans,
      ]
    ),
    "skeleton": Self(
      kind: "skeleton",
      props: [
        "lines": .prop("lines"),
        "rows": .prop("rows"),
        "shape": .prop("shape"),
        "tiles": .prop("tiles"),
        "variant": .prop("variant"),
      ]
    ),
    "spinner": Self(
      kind: "spinner",
      props: [
        "label": .prop("label"),
        "style": .prop("style"),
      ]
    ),
  ]
}
