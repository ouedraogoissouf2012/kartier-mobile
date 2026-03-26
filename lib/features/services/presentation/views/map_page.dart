import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../domain/entities/service_offert.dart';
import '../widgets/service_card.dart';

class MapPage extends StatefulWidget {
  final List<ServiceOffert> services;
  final double userLatitude;
  final double userLongitude;

  const MapPage({
    super.key,
    required this.services,
    required this.userLatitude,
    required this.userLongitude,
  });

  @override
  State<MapPage> createState() => _MapPageState();
}

class _MapPageState extends State<MapPage> {
  ServiceOffert? _selectedService;

  Set<Marker> _buildMarkers() {
    final markers = <Marker>{};

    // Marqueur position utilisateur
    markers.add(Marker(
      markerId: const MarkerId('user'),
      position: LatLng(widget.userLatitude, widget.userLongitude),
      icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
      infoWindow: const InfoWindow(title: 'Ma position'),
    ));

    // Marqueurs prestataires
    for (final service in widget.services) {
      if (service.prestataireLatitude == null || service.prestataireLongitude == null) {
        continue;
      }
      markers.add(Marker(
        markerId: MarkerId(service.id),
        position: LatLng(service.prestataireLatitude!, service.prestataireLongitude!),
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
        infoWindow: InfoWindow(
          title: service.prestataireNom,
          snippet: service.categorie.label,
        ),
        onTap: () => setState(() => _selectedService = service),
      ));
    }

    return markers;
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        GoogleMap(
          initialCameraPosition: CameraPosition(
            target: LatLng(widget.userLatitude, widget.userLongitude),
            zoom: 14.0,
          ),
          markers: _buildMarkers(),
          myLocationEnabled: true,
          myLocationButtonEnabled: false,
          zoomControlsEnabled: false,
          onTap: (_) => setState(() => _selectedService = null),
        ),
        // Fiche prestataire sélectionné (bas de l'écran)
        if (_selectedService != null)
          Positioned(
            left: 16,
            right: 16,
            bottom: 24,
            child: ServiceCard(
              service: _selectedService!,
              onTap: () => setState(() => _selectedService = null),
            ),
          ),
      ],
    );
  }
}
