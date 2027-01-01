/// A cheese on the counter.
struct Cheese {
  /// Its place in ``Cheese/all``.
  var id: Int
  var name: String
  var country: String
  var region: String
  var milk: CheeseMilk
  var kind: CheeseKind
  /// How far away its smell is noticed, from 1 to 5. A matter of opinion.
  var smell: Int
  /// Whether its name is a protected designation of origin in Europe or the United Kingdom.
  var isProtected: Bool
}

enum CheeseMilk: Character, CaseIterable {
  // swiftlint:disable sorted_enum_cases
  case cow = "c"
  case sheep = "s"
  case goat = "g"
  case buffalo = "b"
  case mixed = "m"
  // swiftlint:enable sorted_enum_cases

  var name: String { "\(self)" }
}

enum CheeseKind: Character, CaseIterable {
  // swiftlint:disable sorted_enum_cases
  case fresh = "f"
  case bloomy = "w"
  case washed = "r"
  case stretched = "t"
  case blue = "b"
  case semihard = "s"
  case hard = "h"
  // swiftlint:enable sorted_enum_cases

  var name: String { self == .semihard ? "semi-hard" : "\(self)" }

  /// What this kind of cheese is like.
  var words: String {
    switch self {
    case .fresh: "Days old and mild. Honey likes it."
    case .bloomy: "A white coat over a soft heart."
    case .washed: "Bathed in brine. You smell it first."
    case .stretched: "Pulled like toffee while it is hot."
    case .blue: "Pierced, so that the mould can breathe."
    case .semihard: "Slices well. Gone by midnight."
    case .hard: "Aged and patient. Bring a grater."
    }
  }
}

extension Cheese {
  /// The countries of the counter, in the order of the alphabet.
  static let countries = counter.map(\.country)

  static let all: [Self] = {
    var cheeses: [Self] = []
    for (country, lines) in counter {
      for line in lines.split(separator: "\n") {
        let parts = line.split(separator: "|")
        let marks = Array(parts[2])
        guard
          let milk = CheeseMilk(rawValue: marks[0]),
          let kind = CheeseKind(rawValue: marks[1]),
          let smell = marks[2].wholeNumberValue
        else {
          preconditionFailure("\(line) has no milk, kind and smell")
        }
        cheeses.append(
          Cheese(
            id: cheeses.count, name: String(parts[0]), country: country,
            region: String(parts[1]), milk: milk, kind: kind, smell: smell,
            isProtected: marks.count > 3))
      }
    }
    return cheeses
  }()

  /// The one cheese that is shown and never sold: live maggots make it.
  static let forbidden = "Casu martzu"

  /// A line for each cheese: its name, its region, then a letter for its milk, one for its
  /// kind, a digit for its smell, and a star when its name is protected.
  private static let counter: [(country: String, lines: String)] = [
    (
      "Austria",
      """
      Gailtaler Almkäse|Carinthia|ch3*
      Mondseer|Upper Austria|cr3
      Tiroler Bergkäse|Tyrol|ch3*
      Tiroler Graukäse|Tyrol|cs4*
      Vorarlberger Bergkäse|Vorarlberg|ch3*
      """
    ),
    (
      "Belgium",
      """
      Brusselse kaas|Brussels|cr4
      Chimay|Hainaut|cs3
      Fromage de Herve|Liège|cr5*
      Maredsous|Namur|cs2
      Passendale|West Flanders|cs2
      """
    ),
    (
      "Cyprus",
      """
      Anari|Cyprus|mf1
      Halloumi|Cyprus|ms1*
      """
    ),
    (
      "Denmark",
      """
      Danablu|Denmark|cb4
      Danbo|Denmark|cs3
      Esrom|Zealand|cr4
      Havarti|Zealand|cs2
      Samsø|Samsø|cs2
      """
    ),
    (
      "England",
      """
      Baron Bigod|Suffolk|cw3
      Beacon Fell|Lancashire|cs2*
      Cheddar|Somerset|ch2
      Cheshire|Cheshire|cs2
      Cornish Yarg|Cornwall|cs2
      Derby|Derbyshire|cs1
      Dorset Blue Vinny|Dorset|cb3
      Double Gloucester|Gloucestershire|ch2
      Lancashire|Lancashire|cs2
      Lincolnshire Poacher|Lincolnshire|ch2
      Red Leicester|Leicestershire|ch2
      Shropshire Blue|Nottinghamshire|cb3
      Single Gloucester|Gloucestershire|cs2*
      Stichelton|Nottinghamshire|cb4
      Stilton|Leicestershire|cb4*
      Stinking Bishop|Gloucestershire|cr5
      Sussex Slipcote|Sussex|sf1
      Swaledale|Yorkshire|cs2*
      Tunworth|Hampshire|cw4
      Wensleydale|Yorkshire|cs1
      Wigmore|Berkshire|sw2
      """
    ),
    (
      "Finland",
      """
      Juustoleipä|Ostrobothnia|cf1
      Oltermanni|Finland|cs1
      """
    ),
    (
      "France",
      """
      Abondance|Savoy|cs3*
      Banon|Provence|gw3*
      Beaufort|Savoy|ch3*
      Bleu d'Auvergne|Auvergne|cb4*
      Bleu de Gex|Jura|cb3*
      Bleu des Causses|Aveyron|cb4*
      Boursault|Île-de-France|cw2
      Brie de Meaux|Île-de-France|cw3*
      Brie de Melun|Île-de-France|cw4*
      Brillat-Savarin|Burgundy|cw2
      Brocciu|Corsica|mf1*
      Cabécou|Occitania|gw2
      Camembert de Normandie|Normandy|cw4*
      Cantal|Auvergne|cs3*
      Chabichou du Poitou|Poitou|gw2*
      Chaource|Champagne|cw2*
      Charolais|Burgundy|gw2*
      Chavignol|Berry|gw3*
      Comté|Jura|ch3*
      Coulommiers|Île-de-France|cw3
      Crottin de Chèvre|Berry|gw2
      Fourme d'Ambert|Auvergne|cb3*
      Gaperon|Auvergne|cw3
      Laguiole|Aubrac|cs3*
      Langres|Champagne|cr4*
      Livarot|Normandy|cr5*
      Maroilles|Thiérache|cr5*
      Mimolette|Lille|ch2
      Mont d'Or|Jura|cr4*
      Morbier|Jura|cs3*
      Munster|Vosges|cr5*
      Neufchâtel|Normandy|cw3*
      Ossau-Iraty|Pyrenees|ss2*
      Pélardon|Cévennes|gw2*
      Pont-l'Évêque|Normandy|cr4*
      Pouligny-Saint-Pierre|Berry|gw2*
      Raclette de Savoie|Savoy|cs4
      Reblochon|Savoy|cr3*
      Rocamadour|Quercy|gw2*
      Roquefort|Aveyron|sb5*
      Saint-Félicien|Dauphiné|cw2
      Saint-Marcellin|Dauphiné|cw3
      Saint-Nectaire|Auvergne|cs3*
      Sainte-Maure de Touraine|Touraine|gw2*
      Salers|Auvergne|ch3*
      Selles-sur-Cher|Berry|gw2*
      Tomme de Savoie|Savoy|cs3
      Valençay|Berry|gw2*
      Vieux-Boulogne|Boulogne-sur-Mer|cr5
      Époisses|Burgundy|cr5*
      """
    ),
    (
      "Germany",
      """
      Allgäuer Bergkäse|Allgäu|ch3*
      Allgäuer Emmentaler|Allgäu|ch2*
      Altenburger Ziegenkäse|Thuringia|mw3*
      Cambozola|Allgäu|cb2
      Handkäse|Hesse|cr5
      Harzer|Harz|cr5
      Limburger|Allgäu|cr5
      Obatzda|Bavaria|cf3
      Odenwälder Frühstückskäse|Odenwald|cr4*
      Quark|Germany|cf1
      Tilsiter|Holstein|cs4
      """
    ),
    (
      "Greece",
      """
      Anthotyro|Crete|mf1
      Feta|Greece|mf2*
      Formaella|Arachova|mh2*
      Graviera|Crete|sh2*
      Kasseri|Thessaly|mt2*
      Kefalograviera|Western Greece|mh3*
      Kefalotyri|Greece|mh3
      Kopanisti|Mykonos|mf5*
      Ladotyri|Lesbos|mh2*
      Manouri|Macedonia|mf1*
      Metsovone|Metsovo|mt3*
      Mizithra|Crete|mf1
      San Michali|Syros|ch3*
      """
    ),
    (
      "Ireland",
      """
      Ardrahan|Cork|cr4
      Cashel Blue|Tipperary|cb3
      Coolea|Cork|ch2
      Crozier Blue|Tipperary|sb3
      Durrus|Cork|cr3
      Gubbeen|Cork|cr3
      Imokilly Regato|Cork|ch2*
      Milleens|Cork|cr4
      St Tola|Clare|gf1
      """
    ),
    (
      "Italy",
      """
      Asiago|Veneto|cs2*
      Bagòss|Lombardy|ch3
      Bitto|Lombardy|ch3*
      Bra|Piedmont|cs2*
      Burrata|Apulia|ct1
      Caciocavallo Silano|Calabria|ct3*
      Canestrato Pugliese|Apulia|sh3*
      Casatella Trevigiana|Veneto|cf1*
      Casciotta d'Urbino|Marche|ms1*
      Castelmagno|Piedmont|cb3*
      Casu martzu|Sardinia|ss5
      Crescenza|Lombardy|cf1
      Fiore Sardo|Sardinia|sh3*
      Fontina|Aosta Valley|cs3*
      Gorgonzola|Lombardy|cb4*
      Grana Padano|Po Valley|ch2*
      Mascarpone|Lombardy|cf1
      Montasio|Friuli|cs2*
      Monte Veronese|Veneto|cs2*
      Mozzarella di Bufala|Campania|bt1*
      Murazzano|Piedmont|mf1*
      Parmigiano Reggiano|Emilia-Romagna|ch3*
      Pecorino Romano|Lazio|sh3*
      Pecorino Sardo|Sardinia|sh2*
      Pecorino Siciliano|Sicily|sh3*
      Pecorino Toscano|Tuscany|ss2*
      Piacentinu Ennese|Sicily|sh2*
      Piave|Veneto|ch2*
      Provolone Valpadana|Po Valley|ct3*
      Puzzone di Moena|Trentino|cr5*
      Quartirolo Lombardo|Lombardy|cf2*
      Ragusano|Sicily|ct3*
      Raschera|Piedmont|cs2*
      Ricotta Romana|Lazio|sf1*
      Robiola di Roccaverano|Piedmont|gf2*
      Scamorza|Campania|ct2
      Squacquerone di Romagna|Romagna|cf1*
      Stracchino|Lombardy|cf1
      Taleggio|Lombardy|cr4*
      Toma Piemontese|Piedmont|cs2*
      Vastedda del Belìce|Sicily|st1*
      """
    ),
    (
      "Netherlands",
      """
      Boerenkaas|Netherlands|ch2
      Edam|North Holland|cs1
      Gouda|South Holland|cs2
      Kanterkaas|Friesland|ch2*
      Leerdammer|Gelderland|cs1
      Leidse kaas|Leiden|ch2
      Maasdammer|South Holland|cs2
      Nagelkaas|Friesland|ch2
      Roomano|Friesland|ch2
      """
    ),
    (
      "Norway",
      """
      Brunost|Gudbrandsdal|cs1
      Gamalost|Vik|ch5
      Geitost|Norway|gs1
      Jarlsberg|Vestfold|cs2
      Nøkkelost|Norway|cs2
      Pultost|Hedmark|cf4
      """
    ),
    (
      "Poland",
      """
      Bryndza Podhalańska|Tatra Mountains|sf3*
      Bundz|Tatra Mountains|sf1
      Korycin|Podlasie|cs1
      Oscypek|Tatra Mountains|st2*
      """
    ),
    (
      "Portugal",
      """
      Azeitão|Setúbal|sr3*
      Cabra Transmontano|Trás-os-Montes|gh3*
      Castelo Branco|Beira Baixa|sr4*
      Nisa|Alentejo|ss3*
      Rabaçal|Coimbra|ms2*
      Serpa|Alentejo|sr4*
      Serra da Estrela|Serra da Estrela|sr3*
      São Jorge|Azores|ch3*
      Évora|Alentejo|sh3*
      """
    ),
    (
      "Scotland",
      """
      Caboc|Highlands|cf1
      Crowdie|Highlands|cf1
      Dunlop|Ayrshire|cs1
      Isle of Mull|Mull|ch3
      Lanark Blue|Lanarkshire|sb4
      Strathdon Blue|Highlands|cb3
      """
    ),
    (
      "Slovakia",
      """
      Bryndza|Slovakia|sf3
      Korbáčik|Orava|ct1
      Parenica|Slovakia|st1
      """
    ),
    (
      "Spain",
      """
      Afuega'l Pitu|Asturias|cw3*
      Arzúa-Ulloa|Galicia|cs1*
      Cabrales|Asturias|mb5*
      Garrotxa|Catalonia|gs2
      Gamonéu|Asturias|mb4*
      Idiazabal|Basque Country|ss3*
      La Serena|Extremadura|sr3*
      Mahón-Menorca|Menorca|cs2*
      Majorero|Fuerteventura|gh2*
      Manchego|La Mancha|ss2*
      Murcia al vino|Murcia|gs2*
      Picón Bejes-Tresviso|Cantabria|mb4*
      Roncal|Navarre|sh3*
      San Simón da Costa|Galicia|cs2*
      Tetilla|Galicia|cs1*
      Torta del Casar|Extremadura|sr4*
      Valdeón|León|mb4
      Zamorano|Zamora|sh3*
      """
    ),
    (
      "Sweden",
      """
      Grevé|Sweden|cs2
      Herrgård|Sweden|cs2
      Hushållsost|Sweden|cs1
      Prästost|Sweden|cs3
      Svecia|Sweden|cs2
      Västerbottensost|Västerbotten|ch3
      """
    ),
    (
      "Switzerland",
      """
      Appenzeller|Appenzell|ch4
      Emmentaler|Emmental|ch2
      Gruyère|Fribourg|ch3
      L'Etivaz|Vaud|ch3
      Raclette du Valais|Valais|cs4
      Sbrinz|Lucerne|ch3
      Schabziger|Glarus|ch4
      Tomme vaudoise|Vaud|cw2
      Tête de Moine|Jura|cs4
      Vacherin fribourgeois|Fribourg|cs3
      Vacherin Mont-d'Or|Vaud|cr4
      """
    ),
    (
      "United States",
      """
      Colby|Wisconsin|cs1
      Cream cheese|New York|cf1
      Humboldt Fog|California|gw2
      Liederkranz|New York|cr5
      Maytag Blue|Iowa|cb4
      Monterey Jack|California|cs1
      Mt Tam|California|cw2
      Rogue River Blue|Oregon|cb4
      Teleme|California|cf1
      """
    ),
    (
      "Wales",
      """
      Caerphilly|Caerphilly|cs1
      Gorwydd Caerphilly|Ceredigion|cs2
      Hafod|Ceredigion|ch2
      Perl Las|Carmarthenshire|cb3
      Perl Wen|Carmarthenshire|cw2
      Pwll Mawr|Wales|cs1
      """
    ),
  ]
}
