import 'package:fitplayer_flutter/main.dart';
import 'package:fitplayer_flutter/modules/payment/domain/models/tinkof_terminal_model.dart';

class TinkofTerminalRepo {
  static TinkofTerminalModel _testTerminal = TinkofTerminalModel(
    id: "1749724299786DEMO",
    password: "vvoL4sAtF*u5t&oI",
    type: TypeTynkofTerminal.test,
  );
  static TinkofTerminalModel _prodTerminal = TinkofTerminalModel(
    id: "1749724300027",
    password: "xykuQ!lwyTOfG1L&",
    type: TypeTynkofTerminal.prod,
  );
  static TinkofTerminalModel get currentTerminal {
    return isAppTest ? _testTerminal : _prodTerminal;
  }
}
