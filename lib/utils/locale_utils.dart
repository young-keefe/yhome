import 'dart:io';

class LocaleUtils {
  static String getCountryCode() {
    try {
      final locale = Platform.localeName;
      if (locale.contains('_')) {
        return locale.split('_')[1].toUpperCase();
      }
      return 'US'; // Default fallback
    } catch (e) {
      return 'US'; // Default fallback
    }
  }

  static String getCurrencyCode() {
    final countryCode = getCountryCode();
    
    // Map country codes to currency codes
    switch (countryCode) {
      case 'US':
        return 'USD';
      case 'IN':
        return 'INR';
      case 'GB':
        return 'GBP';
      case 'EU':
      case 'DE':
      case 'FR':
      case 'IT':
      case 'ES':
        return 'EUR';
      case 'JP':
        return 'JPY';
      case 'CN':
        return 'CNY';
      case 'AU':
        return 'AUD';
      case 'CA':
        return 'CAD';
      case 'BR':
        return 'BRL';
      case 'RU':
        return 'RUB';
      case 'KR':
        return 'KRW';
      case 'MX':
        return 'MXN';
      case 'SG':
        return 'SGD';
      case 'HK':
        return 'HKD';
      case 'NZ':
        return 'NZD';
      case 'CH':
        return 'CHF';
      case 'SE':
        return 'SEK';
      case 'NO':
        return 'NOK';
      case 'DK':
        return 'DKK';
      case 'PL':
        return 'PLN';
      case 'TR':
        return 'TRY';
      case 'ZA':
        return 'ZAR';
      case 'TH':
        return 'THB';
      case 'MY':
        return 'MYR';
      case 'ID':
        return 'IDR';
      case 'PH':
        return 'PHP';
      case 'VN':
        return 'VND';
      default:
        return 'USD'; // Default fallback
    }
  }

  static String getLanguageCode() {
    try {
      final locale = Platform.localeName;
      if (locale.contains('_')) {
        return locale.split('_')[0].toLowerCase();
      }
      return 'en'; // Default fallback
    } catch (e) {
      return 'en'; // Default fallback
    }
  }

  static String getTimezone() {
    try {
      // Get system timezone
      final timezone = DateTime.now().timeZoneName;
      
      // Common timezone mappings
      switch (timezone) {
        case 'IST':
          return 'Asia/Calcutta';
        case 'EST':
          return 'America/New_York';
        case 'PST':
          return 'America/Los_Angeles';
        case 'CST':
          return 'America/Chicago';
        case 'MST':
          return 'America/Denver';
        case 'GMT':
          return 'Europe/London';
        case 'CET':
          return 'Europe/Paris';
        case 'JST':
          return 'Asia/Tokyo';
        case 'KST':
          return 'Asia/Seoul';
        case 'CST_CHINA':
          return 'Asia/Shanghai';
        case 'AEST':
          return 'Australia/Sydney';
        case 'NZST':
          return 'Pacific/Auckland';
        default:
          // Try to get timezone from system
          try {
            final now = DateTime.now();
            final offset = now.timeZoneOffset;
            final hours = offset.inHours;
            final minutes = offset.inMinutes % 60;
            
            if (hours == 5 && minutes == 30) {
              return 'Asia/Calcutta'; // India
            } else if (hours == -5) {
              return 'America/New_York'; // EST
            } else if (hours == -8) {
              return 'America/Los_Angeles'; // PST
            } else if (hours == 0) {
              return 'Europe/London'; // GMT
            } else if (hours == 1) {
              return 'Europe/Paris'; // CET
            } else if (hours == 9) {
              return 'Asia/Tokyo'; // JST
            } else if (hours == 8) {
              return 'Asia/Shanghai'; // CST
            }
          } catch (e) {
            // Fallback
          }
          
          return 'UTC'; // Default fallback
      }
    } catch (e) {
      return 'UTC'; // Default fallback
    }
  }

  static String getUnitSystem() {
    final countryCode = getCountryCode();
    
    // Countries that use imperial system
    const imperialCountries = ['US', 'LR', 'MM'];
    
    if (imperialCountries.contains(countryCode)) {
      return 'imperial';
    } else {
      return 'metric';
    }
  }
}
