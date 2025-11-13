import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import '../../services/location_service.dart';
import '../../viewmodels/chat_view_model.dart';
import '../../services/chat_service.dart';
import '../../services/storage_service.dart';
import '../../utils/error_handler.dart';

class LocationScreen extends StatefulWidget {
  final String chatId;
  final String? locationString; // Optional: existing location to view
  final bool isViewOnly; // If true, just view the location, don't send it

  const LocationScreen({
    super.key,
    required this.chatId,
    this.locationString,
    this.isViewOnly = false,
  });

  @override
  State<LocationScreen> createState() => _LocationScreenState();
}

class _LocationScreenState extends State<LocationScreen> {
  final LocationService _locationService = LocationService();
  GoogleMapController? _mapController;
  LatLng? _currentLocation;
  LatLng? _selectedLocation;
  bool _isLoading = true;
  Set<Marker> _markers = {};

  @override
  void initState() {
    super.initState();
    
    // Add safety delay and error handling
    WidgetsBinding.instance.addPostFrameCallback((_) {
      try {
        if (widget.isViewOnly && widget.locationString != null) {
          _loadSharedLocation();
        } else {
          _getCurrentLocation();
        }
      } catch (e) {
        print('InitState Error: $e');
        if (mounted) {
          ErrorHandler.showErrorSnackBar(
              context, 'Error initializing location: ${e.toString()}');
        }
      }
    });
  }

  @override
  void dispose() {
    _mapController?.dispose();
    super.dispose();
  }

  void _loadSharedLocation() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final viewModel = Provider.of<ChatViewModel>(context, listen: false);
      final messages = viewModel.messages;
      
      // Find message that matches the location string
      final message = messages.firstWhere(
        (m) => m.content == widget.locationString,
        orElse: () => throw Exception('Location not found'),
      );
      
      final location = viewModel.getLocationFromMessage(message);
      
      if (location != null) {
        setState(() {
          _selectedLocation = location;
          _markers = {
            Marker(
              markerId: const MarkerId('shared_location'),
              position: location,
              infoWindow: InfoWindow(title: 'Shared Location', snippet: widget.locationString),
            ),
          };
        });
      } else {
        throw Exception('Invalid location data');
      }
    } catch (e) {
      if (context.mounted) {
        ErrorHandler.showErrorSnackBar(
            context, 'Error loading location: ${e.toString()}');
      }
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  void _getCurrentLocation() async {
    setState(() {
      _isLoading = true;
    });

    try {
      // Add a small delay to ensure the widget is built
      await Future.delayed(const Duration(milliseconds: 500));
      
      final position = await _locationService.getCurrentLocation();
      final latLng = _locationService.getLatLngFromPosition(position);
      
      if (mounted) {
        setState(() {
          _currentLocation = latLng;
          _selectedLocation = latLng;
          _markers = {
            Marker(
              markerId: const MarkerId('current_location'),
              position: latLng,
              infoWindow: const InfoWindow(title: 'Your Location'),
            ),
          };
        });
      }
    } catch (e) {
      if (mounted) {
        print('Location Error: $e'); // Debug print
        
        // Set a default location if we can't get current location
        const defaultLocation = LatLng(31.5017, 34.4668); // Gaza coordinates
        setState(() {
          _selectedLocation = defaultLocation;
          _markers = {
            Marker(
              markerId: const MarkerId('default_location'),
              position: defaultLocation,
              infoWindow: const InfoWindow(title: 'Default Location (Gaza)'),
            ),
          };
        });
        
        ErrorHandler.showErrorSnackBar(
            context, 'Could not get your location: ${e.toString()}. Using default location.');
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.isViewOnly ? 'Shared Location' : 'Share Location'),
      ),
      body: _buildBody(context),
      floatingActionButton: widget.isViewOnly
          ? null
          : FloatingActionButton(
              onPressed: _selectedLocation != null ? () => _sendLocation(context) : null,
              child: const Icon(Icons.send),
            ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final initialLocation = _selectedLocation ?? const LatLng(0, 0);

    return Stack(
      children: [
        GoogleMap(
          initialCameraPosition: CameraPosition(
            target: initialLocation,
            zoom: 15,
          ),
          markers: _markers,
          onMapCreated: (controller) {
            _mapController = controller;
          },
          myLocationEnabled: true,
          myLocationButtonEnabled: true,
          onTap: widget.isViewOnly ? null : _onMapTap,
        ),
        if (!widget.isViewOnly)
          Positioned(
            bottom: 16,
            left: 16,
            right: 16,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  _selectedLocation != null
                      ? 'Selected location: ${_locationService.formatLocationAsString(_selectedLocation!)}'
                      : 'Tap on the map to select a location to share',
                  style: const TextStyle(fontSize: 16),
                ),
              ),
            ),
          ),
      ],
    );
  }

  void _onMapTap(LatLng position) {
    setState(() {
      _selectedLocation = position;
      _markers = {
        Marker(
          markerId: const MarkerId('selected_location'),
          position: position,
          infoWindow: const InfoWindow(title: 'Selected Location'),
        ),
      };
    });
  }

  void _sendLocation(BuildContext context) async {
    if (_selectedLocation == null) return;

    try {
      final viewModel = Provider.of<ChatViewModel>(context, listen: false);
      await viewModel.sendLocationMessage(widget.chatId, _selectedLocation!);
      
      if (context.mounted) {
        context.pop();
      }
    } catch (e) {
      if (context.mounted) {
        ErrorHandler.showErrorSnackBar(
            context, 'Error sharing location: ${e.toString()}');
      }
    }
  }
} 