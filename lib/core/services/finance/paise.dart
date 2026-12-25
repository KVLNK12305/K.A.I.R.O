/// Money is stored as rupees in a double, which holds any whole-paisa amount exactly.
/// Adding doubles is what drifts (0.1 + 0.2 is not 0.3), so all adding goes through whole paise here.
int _paise(double rupees) => rupees.isFinite ? (rupees * 100).round() : 0;

/// To the nearest paisa.
double roundMoney(double rupees) => _paise(rupees) / 100;

double addMoney(double a, double b) => (_paise(a) + _paise(b)) / 100;

double subtractMoney(double a, double b) => (_paise(a) - _paise(b)) / 100;

double sumMoney(Iterable<double> amounts) => amounts.fold(0, (sum, a) => sum + _paise(a)) / 100;
