/// Result returned by the map-based address picker.
class AddressResult {
  const AddressResult({
    required this.lat,
    required this.lng,
    required this.addressText,
  });

  final double lat;
  final double lng;
  final String addressText;
}
