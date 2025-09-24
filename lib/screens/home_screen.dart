import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_application_8/screens/attendance_summart_screen.dart';
import 'attendance_screen.dart';
import 'attendance_history_screen.dart';
import '../services/firebase_service.dart';

// Assuming you have this enum defined elsewhere
// enum AttendanceMode { checkIn, checkOut }

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  bool _isLoading = true;
  String _firebaseStatus = 'Initializing...';
  Color _firebaseStatusColor = Colors.grey;
  Map<String, dynamic> _syncStatus = {};
  bool _isReconnecting = false;
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _scrollController = ScrollController();
    _initializeServices();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Re-initialize or check connection when app resumes from background
    if (state == AppLifecycleState.resumed) {
      _initializeServices();
    }
  }

  Future<void> _initializeServices() async {
    if (!mounted) return;

    try {
      setState(() {
        _isLoading = true;
        _firebaseStatus = 'Initializing Firebase...';
        _firebaseStatusColor = Colors.orange;
      });

      await FirebaseService.initialize();
      _syncStatus = FirebaseService.getSyncStatus();

      if (mounted) {
        setState(() {
          _isLoading = false;
          _updateFirebaseStatus();
        });
      }
    } catch (e) {
      debugPrint('Error initializing services: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
          _firebaseStatus = 'Initialization Error';
          _firebaseStatusColor = Colors.red;
        });
      }
    }
  }

  void _updateFirebaseStatus() {
    if (FirebaseService.hasPermissionError) {
      _firebaseStatus = 'Permission Denied';
      _firebaseStatusColor = Colors.red;
    } else if (FirebaseService.isInitialized) {
      _firebaseStatus = 'Online';
      _firebaseStatusColor = Colors.green;
    } else if (FirebaseService.isOfflineMode) {
      _firebaseStatus = 'Offline Mode';
      _firebaseStatusColor = Colors.orange;
    } else {
      _firebaseStatus = 'Disconnected';
      _firebaseStatusColor = Colors.red;
    }
  }

  Future<void> _attemptReconnection() async {
    if (_isReconnecting) return;
    if (FirebaseService.isInitialized) {
      _showSnackBar('Already connected.', Colors.green);
      return;
    }

    setState(() {
      _isReconnecting = true;
      _firebaseStatus = 'Reconnecting...';
      _firebaseStatusColor = Colors.blue;
    });

    try {
      bool success = await FirebaseService.attemptReconnection();
      _syncStatus = FirebaseService.getSyncStatus();

      if (mounted) {
        setState(() {
          _isReconnecting = false;
          _updateFirebaseStatus();
        });
        if (success) {
          _showSnackBar('Reconnection successful!', Colors.green);
        } else {
          _showSnackBar('Reconnection failed. Check your internet connection.', Colors.red);
        }
      }
    } catch (e) {
      debugPrint('Reconnection error: $e');
      if (mounted) {
        setState(() {
          _isReconnecting = false;
          _updateFirebaseStatus();
        });
        _showSnackBar('Reconnection error: $e', Colors.red);
      }
    }
  }

  void _showSnackBar(String message, Color color) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: color,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  void _showSyncStatusDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Sync Status Details'),
          content: SingleChildScrollView(
            child: ListBody(
              children: [
                _buildStatusRow('Initialized', _syncStatus['initialized']?.toString() ?? 'false'),
                _buildStatusRow('Offline Mode', _syncStatus['offlineMode']?.toString() ?? 'false'),
                _buildStatusRow('Permission Error', _syncStatus['hasPermissionError']?.toString() ?? 'false'),
                _buildStatusRow('Local Records', _syncStatus['localRecordsCount']?.toString() ?? '0'),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Close'),
            ),
            if (!FirebaseService.isInitialized)
              TextButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  _attemptReconnection();
                },
                child: const Text('Retry Connection'),
              ),
          ],
        );
      },
    );
  }

  Widget _buildStatusRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: _isLoading ? _buildLoadingScreen() : _buildMainContent(),
      ),
    );
  }

  Widget _buildLoadingScreen() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 16),
          Text(
            _firebaseStatus,
            style: const TextStyle(fontSize: 16),
          ),
        ],
      ),
    );
  }

  Widget _buildMainContent() {
    return CustomScrollView(
      controller: _scrollController,
      slivers: [
        _buildSliverAppBar(),
        SliverToBoxAdapter(
          child: _buildStatusIndicator(),
        ),
        SliverPadding(
          padding: const EdgeInsets.all(24.0),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 16.0,
              mainAxisSpacing: 16.0,
              childAspectRatio: 0.9,
            ),
            delegate: SliverChildListDelegate([
              _buildNavigationCard(
                'Check In',
                Icons.login,
                Colors.green,
                () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const AttendanceScreen(mode: AttendanceMode.checkIn),
                    ),
                  );
                },
              ),
              _buildNavigationCard(
                'Check Out',
                Icons.logout,
                Colors.red,
                () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const AttendanceScreen(mode: AttendanceMode.checkOut),
                    ),
                  );
                },
              ),
              _buildNavigationCard(
                'View History',
                Icons.history,
                Colors.blue,
                () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const AttendanceHistoryScreen(),
                    ),
                  );
                },
              ),
              _buildNavigationCard(
                'View Summary',
                Icons.analytics,
                Colors.purple,
                () {
                  // Navigate to a new screen for attendance summary
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => const AttendanceSummaryScreen(),
                    ),
                  );
                },
              ),
            ]),
          ),
        ),
      ],
    );
  }

  Widget _buildSliverAppBar() {
    return SliverAppBar(
      expandedHeight: 200.0,
      floating: false,
      pinned: true,
      backgroundColor: Colors.blue.shade700,
      elevation: 0,
      flexibleSpace: FlexibleSpaceBar(
        centerTitle: false,
        titlePadding: const EdgeInsets.only(left: 24, bottom: 16),
        title: const Text('Face Attendance', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        background: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.blue,
                Colors.lightBlue,
              ],
            ),
          ),
          child: const Center(
            child: Icon(Icons.face_retouching_natural, size: 80, color: Colors.white),
          ),
        ),
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.refresh, color: Colors.white),
          onPressed: _isReconnecting ? null : _attemptReconnection,
          tooltip: 'Retry Connection',
        ),
      ],
    );
  }

  Widget _buildStatusIndicator() {
    final hasLocalRecords = _syncStatus['localRecordsCount'] > 0;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: hasLocalRecords ? Colors.orange.shade100 : Colors.grey.shade100,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: hasLocalRecords ? Colors.orange.shade200 : Colors.grey.shade200,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'System Status',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: hasLocalRecords ? Colors.orange.shade800 : Colors.black87,
                ),
              ),
              IconButton(
                icon: Icon(
                  Icons.info_outline,
                  color: hasLocalRecords ? Colors.orange.shade800 : Colors.black54,
                  size: 20,
                ),
                onPressed: _showSyncStatusDialog,
                tooltip: 'Show detailed status',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Icon(
                _isReconnecting
                    ? Icons.sync_problem
                    : (FirebaseService.isInitialized ? Icons.cloud_done : Icons.cloud_off),
                color: _firebaseStatusColor,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _firebaseStatus,
                  style: TextStyle(
                    color: _firebaseStatusColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (_isReconnecting)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
          if (hasLocalRecords)
            Padding(
              padding: const EdgeInsets.only(top: 8.0),
              child: Text(
                '${_syncStatus['localRecordsCount']} records waiting to sync.',
                style: TextStyle(fontSize: 14, color: Colors.orange.shade700),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildNavigationCard(
    String title,
    IconData icon,
    Color color,
    VoidCallback onTap,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color.withOpacity(0.05),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withOpacity(0.2)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: color.withOpacity(0.15),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 40, color: color),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: color.darken(0.3), // Using a darker shade for text
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

// Extension to darken colors for better contrast
extension ColorBrightness on Color {
  Color darken([double amount = .1]) {
    assert(amount >= 0 && amount <= 1);
    final hsl = HSLColor.fromColor(this);
    final hslDark = hsl.withLightness((hsl.lightness - amount).clamp(0.0, 1.0));
    return hslDark.toColor();
  }
}