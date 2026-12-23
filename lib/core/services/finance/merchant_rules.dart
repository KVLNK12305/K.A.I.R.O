/// Which shops and tags the app recognises by name. Short names only count as whole words,
/// so "Chocolate House" isn't Ola and "Pineapple Traders" isn't Apple.
abstract final class MerchantRules {
  static RegExp _named(String anywhere, [String words = r'(?!)']) =>
      RegExp('$anywhere|(?<![a-z])(?:$words)(?![a-z])', caseSensitive: false);

  static final _brands = <(RegExp, String)>[
    (_named('swiggy'), 'Swiggy'),
    (_named('zomato'), 'Zomato'),
    (_named('blinkit'), 'Blinkit'),
    (_named('zepto'), 'Zepto'),
    (_named('instamart'), 'Instamart'),
    (_named('bigbasket'), 'BigBasket'),
    (_named('uberindia|uberrides|ubertrip|ubereats', 'uber'), 'Uber'),
    (_named('olacabs|olamoney|olaelectric', 'ola'), 'Ola'),
    (_named('rapido'), 'Rapido'),
    (_named('netflix'), 'Netflix'),
    (_named('spotify'), 'Spotify'),
    (_named('amazon|amzn'), 'Amazon'),
    (_named('flipkart'), 'Flipkart'),
    (_named('myntra'), 'Myntra'),
    (_named('(?!)', 'zara'), 'Zara'),
    (_named('zerodha'), 'Zerodha'),
    (_named('groww'), 'Groww'),
    (_named('airtel'), 'Airtel'),
    (_named('jiofiber|jiomart|jioprepaid|jiopostpaid|jiorecharge|jioinapp', 'jio|myjio'), 'Jio'),
    (_named('irctc'), 'IRCTC'),
  ];

  static final _tags = <(RegExp, String)>[
    (
      _named(
          'swiggy|zomato|mcdonald|starbucks|domino|burger|pizza|chaayos|restaurant|blinkit|zepto|instamart|bigbasket|grocery|supermarket',
          r'kfc|subway|cafe|dining'),
      'Food'
    ),
    (
      _named('uberindia|uberrides|ubertrip|olacabs|olamoney|rapido|petrol|diesel|indian oil|iocl|hpcl|bpcl|fastag|irctc|airline',
          'uber|ola|metro|fuel|shell|toll|flights?'),
      'Transport'
    ),
    (
      _named('netflix|spotify|youtube|prime video|hotstar|google storage|github|chatgpt|openai|midjourney|digitalocean',
          'apple|claude|aws'),
      'Subscriptions'
    ),
    (_named('amazon|flipkart|myntra|meesho|nykaa|uniqlo|decathlon|shopping', 'ajio|zara|h&m'), 'Shopping'),
    (_named('electricity|bescom|airtel|broadband|billdesk|jiofiber|jioprepaid|jiopostpaid|jiorecharge', 'water|gas|jio|myjio|wifi|bills?|billpay'), 'Bills'),
    (_named('cultfit|cult\\.fit|fitness|pharmacy|pharmeasy|medplus|hospital|clinic', 'cult|gym|apollo|1mg'), 'Health'),
    (_named('bookmyshow|cinepolis|cinema|playstation', 'pvr|inox|movies?|steam'), 'Entertainment'),
  ];

  /// "If not you, call…", "For billing help…": about the bank, not the payment.
  static final _footer = RegExp(
    r"\b(?:if\s+(?:it(?:'s| is| was)?\s+)?not\s+(?:you|done)|not\s+(?:you|u)\s*\?|for\s+(?:any\s+)?(?:help|quer|assist|billing|dispute|support|more|detail)|queries|call\s+\d).*$",
    caseSensitive: false,
    dotAll: true,
  );

  static String? brand(String name) {
    for (final (pattern, brand) in _brands) {
      if (pattern.hasMatch(name)) return brand;
    }
    return null;
  }

  /// The tag for a payment, or null. The payee decides; the rest of the message only helps if it can't.
  static String? tag(String payee, String message) {
    for (final text in [payee, message.replaceFirst(_footer, '')]) {
      for (final (pattern, tag) in _tags) {
        if (pattern.hasMatch(text)) return tag;
      }
    }
    return null;
  }
}
