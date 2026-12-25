import TesseraTerminalANSI
import TesseraTerminalBuffer
import TesseraTerminalCore

/// The images the renderer has sent from the data of the frames that place them.
///
/// Each distinct picture has an id of its own, whatever a program calls it, and stays sent
/// while a frame places it. One that leaves the screen stays sent too, within ``budget``,
/// so that going back to it sends nothing.
struct SentImages {
  private struct Image {
    let id: KittyImageID
    let format: KittyImageFormat
    /// The storages the picture was placed from in this frame or the last, one for each
    /// copy the program holds: its own, not copies. Off the screen, one of them.
    var storages: [Storage]
    /// The bytes it takes in the terminal.
    let bytes: Int
    var lastFrame: Int
  }

  private struct Storage {
    let data: [UInt8]
    var lastFrame: Int

    func holds(_ other: [UInt8]) -> Bool {
      data.withUnsafeBufferPointer { bytes in
        other.withUnsafeBufferPointer {
          $0.baseAddress == bytes.baseAddress && $0.count == bytes.count
        }
      }
    }
  }

  /// The bytes of pictures off the screen that are left in the terminal, and with them the
  /// most of a program's pixels that are held here after it let them go.
  ///
  /// A terminal drops images on its own past a quota, 320 MB in Kitty and Ghostty, and
  /// says nothing, which would leave a picture blank. 64 MiB keeps about eight pictures of
  /// 1920 by 1080 pixels and leaves the rest of the quota to the pictures on screen and to
  /// those a program sends itself.
  let budget: Int

  /// How often the pixels of two pictures have been compared, which takes as long as the
  /// pictures are large.
  private(set) var comparisons = 0

  private var images: [Image] = []
  private var frame = 0
  /// Ids are given out from the upper half, away from the low numbers a program picks for
  /// the images it sends itself.
  private var nextID: UInt32 = 1 << 31

  init(budget: Int) {
    self.budget = budget
  }

  private static func placed(_ placed: PlacedImage, as id: KittyImageID) -> PlacedImage {
    var placed = placed
    placed.placement.id = id
    placed.transmission = nil
    return placed
  }
  mutating func startFrame() {
    frame &+= 1
  }

  /// `placed` under the id its picture was sent with, without its data; as it is where the
  /// frame gives no data for it or the picture was not sent.
  mutating func known(_ placed: PlacedImage) -> PlacedImage {
    guard let transmission = placed.transmission, let index = index(of: transmission)
    else {
      return placed
    }
    return Self.placed(placed, as: images[index].id)
  }

  /// `placed` under the id of its picture, without its data, and the transmission to send
  /// ahead of it where the terminal does not have the picture.
  mutating func place(
    _ placed: PlacedImage
  ) -> (image: PlacedImage, transmission: KittyGraphicsTransmission?) {
    guard var transmission = placed.transmission else {
      return (placed, nil)
    }
    if let index = index(of: transmission) {
      let data = transmission.data
      if let held = images[index].storages.firstIndex(where: { $0.holds(data) }) {
        images[index].storages[held].lastFrame = frame
      } else {
        images[index].storages.append(Storage(data: data, lastFrame: frame))
      }
      images[index].lastFrame = frame
      return (Self.placed(placed, as: images[index].id), nil)
    }
    transmission.id = KittyImageID(rawValue: nextID)
    nextID &+= 1
    images.append(
      Image(
        id: transmission.id, format: transmission.format,
        storages: [Storage(data: transmission.data, lastFrame: frame)],
        bytes: max(transmission.data.count, placed.storedBytes), lastFrame: frame))
    return (Self.placed(placed, as: transmission.id), transmission)
  }

  /// Lets go of the storages this frame did not place, and forgets the pictures off the
  /// screen that no longer fit the budget, the longest off it first, whose ids it returns.
  mutating func expire() -> [KittyImageID] {
    for index in images.indices {
      if images[index].lastFrame == frame {
        images[index].storages.removeAll { $0.lastFrame != frame }
      } else if images[index].storages.count > 1 {
        images[index].storages.removeSubrange(1...)
      }
    }
    var held = images.reduce(0) { $0 + ($1.lastFrame == frame ? 0 : $1.bytes) }
    guard held > budget else {
      return []
    }
    let now = frame
    var expired: [KittyImageID] = []
    let unplaced = images.filter { $0.lastFrame != now }.sorted {
      $0.lastFrame < $1.lastFrame
    }
    for image in unplaced where held > budget {
      held -= image.bytes
      expired.append(image.id)
    }
    images.removeAll { expired.contains($0.id) }
    return expired
  }

  /// Forgets every picture and returns their ids.
  mutating func removeAll() -> [KittyImageID] {
    defer { images.removeAll() }
    return images.map(\.id)
  }

  /// The picture `transmission` sends. One placed from the same storage is looked for
  /// first, which compares no pixels.
  private mutating func index(of transmission: KittyGraphicsTransmission) -> Int? {
    let data = transmission.data
    let format = transmission.format
    if let index = images.firstIndex(where: { image in
      image.format == format && image.storages.contains { $0.holds(data) }
    }) {
      return index
    }
    for index in images.indices where images[index].format == format {
      comparisons += 1
      if images[index].storages[0].data == data {
        return index
      }
    }
    return nil
  }
}
