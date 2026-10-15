import 'package:flutter_test/flutter_test.dart';
import 'package:gurgalli_buyer/src/location/location_service.dart';

void main() {
  group('areaFromGeocoder', () {
    test('drops the city, state, pincode, and country that Android repeats '
        'in the street', () {
      expect(
        areaFromGeocoder(
          street:
              'E-18, Chayadeep-II Colony, Mahesh Nagar, Gopal Pura Mode, '
              'Jaipur, Rajasthan 302015, India',
          city: 'Jaipur',
          state: 'Rajasthan',
          pincode: '302015',
          country: 'India',
        ),
        'E-18, Chayadeep-II Colony, Mahesh Nagar, Gopal Pura Mode',
      );
    });

    test('keeps a plain street as it is', () {
      expect(
        areaFromGeocoder(street: '80 Feet Road', city: 'Jaipur'),
        '80 Feet Road',
      );
    });

    test('removes repeated parts', () {
      expect(
        areaFromGeocoder(
          street: 'Mahesh Nagar, mahesh nagar, Jaipur',
          city: 'Jaipur',
        ),
        'Mahesh Nagar',
      );
    });

    test('falls back to the road and locality when the street is no use', () {
      expect(
        areaFromGeocoder(
          street: 'Jaipur, Rajasthan 302015, India',
          thoroughfare: '80 Feet Road',
          subLocality: 'Mahesh Nagar',
          city: 'Jaipur',
          state: 'Rajasthan',
          pincode: '302015',
          country: 'India',
        ),
        '80 Feet Road, Mahesh Nagar',
      );
    });

    test('drops a map plus code', () {
      expect(
        areaFromGeocoder(
          street:
              'WQ6P+XW7, Ganpati Nagar, Jaipur Nagar Nigam Area, Jaipur, '
              'Rajasthan 302006, India',
          city: 'Jaipur',
          state: 'Rajasthan',
          pincode: '302006',
          country: 'India',
        ),
        'Ganpati Nagar, Jaipur Nagar Nigam Area',
      );
      // A house number with a plus sign in it is not a plus code.
      expect(areaFromGeocoder(street: 'A+B Tower'), 'A+B Tower');
    });

    test('is empty when the geocoder knows nothing', () {
      expect(areaFromGeocoder(), '');
      expect(areaFromGeocoder(street: '  ', city: 'Jaipur'), '');
    });
  });
}
