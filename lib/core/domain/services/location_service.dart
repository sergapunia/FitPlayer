import 'package:fitplayer_flutter/core/domain/services/dev_log.dart';
import 'package:flutter/material.dart';
import 'package:country_ip/country_ip.dart';

class LocationService {
  static Future<bool> isRu() async {
    return await logUserCountry();
  }

  static String getLocalLang(BuildContext context) {
    Locale locale = Localizations.localeOf(context);
    String languageCode = locale.languageCode;
    String? countryCode = locale.countryCode;
    log('Язык: $languageCode, Страна: $countryCode');
    return languageCode;
  }

  static Future<bool> logUserCountry() async {
    final response = await CountryIp.find();
    if (response != null) {
      log('User IP: ${response.ip}');
      log('Country: ${response.country}');
      log('Country Code: ${response.countryCode}');
      if (response.countryCode == 'RU') {
        log('User is from Russia');
        return true;
      } else {
        log('User is NOT from Russia');
        return false;
      }
    } else {
      log('Country detection failed — fail-closed (not RU)');
      return false;
    }
  }
}
