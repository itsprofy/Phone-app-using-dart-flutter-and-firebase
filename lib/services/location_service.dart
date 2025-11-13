import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class LocationService {
  // Get the current device location
  Future<Position> getCurrentLocation() async {
    try {
      bool serviceEnabled;
      LocationPermission permission;

      // Check if location services are enabled
      serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        throw Exception('Location services are disabled. Please enable location services in your device settings.');
      }

      // Check location permission
      permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          throw Exception('Location permissions are denied. Please allow location access in app settings.');
        }
      }
      
      if (permission == LocationPermission.deniedForever) {
        throw Exception('Location permissions are permanently denied. Please enable location access in app settings.');
      } 

      // Get current position with timeout
      return await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 15),
      );
    } catch (e) {
      if (e.toString().contains('Location services are disabled') || 
          e.toString().contains('permissions')) {
        rethrow;
      } else {
        throw Exception('Failed to get current location: ${e.toString()}');
      }
    }
  }
  
  // Get LatLng from Position
  LatLng getLatLngFromPosition(Position position) {
    return LatLng(position.latitude, position.longitude);
  }
  
  // Calculate distance between two locations in kilometers
  double calculateDistance(LatLng start, LatLng end) {
    return Geolocator.distanceBetween(
      start.latitude, 
      start.longitude, 
      end.latitude, 
      end.longitude,
    ) / 1000; // Convert meters to kilometers
  }
  
  // Format location as a string (for messages)
  String formatLocationAsString(LatLng location) {
    return 'Lat: ${location.latitude.toStringAsFixed(4)}, Lng: ${location.longitude.toStringAsFixed(4)}';
  }
  
  // Create location metadata for messages
  Map<String, dynamic> createLocationMetadata(LatLng location) {
    return {
      'latitude': location.latitude,
      'longitude': location.longitude,
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    };
  }
  
  // Extract LatLng from message metadata
  LatLng? extractLatLngFromMetadata(Map<String, dynamic>? metadata) {
    if (metadata == null || !metadata.containsKey('latitude') || !metadata.containsKey('longitude')) {
      return null;
    }
    
    try {
      return LatLng(
        (metadata['latitude'] as num).toDouble(),
        (metadata['longitude'] as num).toDouble(),
      );
    } catch (e) {
      return null;
    }
  }
  
  // Get location stream with error handling
  Stream<Position> getLocationStream() {
    return Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10, // Update every 10 meters
      ),
    );
  }
} 