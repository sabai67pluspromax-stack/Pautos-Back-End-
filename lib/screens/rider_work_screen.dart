import 'package:flutter/material.dart';

import '../api.dart';
import '../theme/app_theme.dart';
import '../widgets/ui.dart';

class _RiderJob {
  const _RiderJob({
    required this.id,
    required this.category,
    required this.status,
    required this.statusLabel,
    required this.instructions,
    required this.pickupAddress,
    required this.dropoffAddress,
    required this.itemBudget,
    required this.serviceFee,
    required this.customerName,
    required this.customerPhone,
    required this.nextStatuses,
  });

  final int id;
  final String category;
  final String status;
  final String statusLabel;
  final String instructions;
  final String pickupAddress;
  final String dropoffAddress;
  final double? itemBudget;
  final double serviceFee;
  final String? customerName;
  final String? customerPhone;
  final List<Map<String, String>> nextStatuses;

  factory _RiderJob.fromJson(Map<String, dynamic> json) {
    final category = Map<String, dynamic>.from(json['category'] as Map);
    final customer = json['customer'] is Map
        ? Map<String, dynamic>.from(json['customer'] as Map)
        : null;
    final rawNextStatuses = json['next_statuses'];
    return _RiderJob(
      id: json['id'] as int,
      category: category['name'] as String,
      status: json['status'] as String,
      statusLabel: json['status_label'] as String,
      instructions: json['instructions'] as String,
      pickupAddress: json['pickup_address'] as String,
      dropoffAddress: json['dropoff_address'] as String,
      itemBudget: (json['item_budget'] as num?)?.toDouble(),
      serviceFee: (json['service_fee'] as num).toDouble(),
      customerName: customer?['name'] as String?,
      customerPhone: customer?['phone'] as String?,
      nextStatuses: rawNextStatuses is List
          ? rawNextStatuses
                .map((item) => Map<String, String>.from(item as Map))
                .toList()
          : const [],
    );
  }
}

class RiderAvailableScreen extends StatefulWidget {
  const RiderAvailableScreen({super.key, required this.onJobAccepted});

  final VoidCallback onJobAccepted;

  @override
  State<RiderAvailableScreen> createState() => _RiderAvailableScreenState();
}

class _RiderAvailableScreenState extends State<RiderAvailableScreen> {
  final _api = ApiClient.instance;
  List<_RiderJob> _requests = [];
  String _availability = 'offline';
  String _verification = 'pending';
  bool _canAccept = false;
  bool _loading = true;
  bool _updatingAvailability = false;
  int? _actingOnRequest;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadRequests();
  }

  Future<void> _loadRequests() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final response = await _api.get('/rider/requests');
      final raw = response['requests'];
      if (raw is! List) {
        throw const FormatException('Unexpected available requests response.');
      }
      final requests = raw
          .map(
            (item) =>
                _RiderJob.fromJson(Map<String, dynamic>.from(item as Map)),
          )
          .toList();
      if (!mounted) return;
      setState(() {
        _requests = requests;
        _availability = response['availability'] as String;
        _verification = response['verification'] as String;
        _canAccept = response['can_accept'] as bool;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _loading = false;
        });
      }
    } on FormatException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _loading = false;
        });
      }
    } on TypeError catch (_) {
      if (mounted) {
        setState(() {
          _error = 'The server returned invalid available-request data.';
          _loading = false;
        });
      }
    }
  }

  Future<void> _toggleAvailability() async {
    final next = _availability == 'available' ? 'offline' : 'available';
    setState(() {
      _updatingAvailability = true;
      _error = null;
    });
    try {
      final response = await _api.post(
        '/rider/availability',
        data: {'availability': next},
      );
      if (!mounted) return;
      setState(() => _availability = response['availability'] as String);
      await _loadRequests();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _updatingAvailability = false);
    }
  }

  Future<void> _actOnRequest(_RiderJob job, {required bool accept}) async {
    setState(() {
      _actingOnRequest = job.id;
      _error = null;
    });
    try {
      await _api.post(
        accept
            ? '/rider/requests/${job.id}/accept'
            : '/rider/requests/${job.id}/decline',
      );
      if (!mounted) return;
      if (accept) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Request accepted.')));
        widget.onJobAccepted();
      } else {
        await _loadRequests();
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _actingOnRequest = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (_loading && _requests.isEmpty && _error == null) {
      return Center(child: CircularProgressIndicator(color: c.orange));
    }

    return RefreshIndicator(
      onRefresh: _loadRequests,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Available requests',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            'Browse errands and accept a job when you are ready.',
            style: TextStyle(color: c.muted),
          ),
          const SizedBox(height: 16),
          AppCard(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'You are ${_availability.replaceAll('_', ' ')}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _verification == 'approved'
                            ? 'Go online to accept requests.'
                            : 'Approval is required before you can accept a request.',
                        style: TextStyle(color: c.muted, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                if (_availability != 'busy')
                  FilledButton(
                    onPressed: _updatingAvailability
                        ? null
                        : _toggleAvailability,
                    child: _updatingAvailability
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(
                            _availability == 'available'
                                ? 'Go offline'
                                : 'Go online',
                          ),
                  ),
              ],
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 14),
            ErrorBanner(_error!),
          ],
          if (_loading && _requests.isNotEmpty) ...[
            const SizedBox(height: 12),
            const LinearProgressIndicator(),
          ],
          if (_requests.isEmpty && _error == null) ...[
            const SizedBox(height: 24),
            const EmptyState(
              icon: Icons.inbox_outlined,
              title: 'No requests right now',
              message: 'Pull down to refresh and check again later.',
            ),
          ],
          for (final job in _requests) ...[
            const SizedBox(height: 14),
            _JobCard(
              job: job,
              canAccept: _canAccept,
              acting: _actingOnRequest == job.id,
              onAccept: () => _actOnRequest(job, accept: true),
              onDecline: () => _actOnRequest(job, accept: false),
            ),
          ],
        ],
      ),
    );
  }
}

class RiderJobsScreen extends StatefulWidget {
  const RiderJobsScreen({super.key});

  @override
  State<RiderJobsScreen> createState() => _RiderJobsScreenState();
}

class _RiderJobsScreenState extends State<RiderJobsScreen> {
  final _api = ApiClient.instance;
  List<_RiderJob> _jobs = [];
  double _earnings = 0;
  bool _loading = true;
  int? _updatingJob;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadJobs();
  }

  Future<void> _loadJobs() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final response = await _api.get('/rider/jobs');
      final raw = response['jobs'];
      if (raw is! List) {
        throw const FormatException('Unexpected jobs response.');
      }
      final jobs = raw
          .map(
            (item) =>
                _RiderJob.fromJson(Map<String, dynamic>.from(item as Map)),
          )
          .toList();
      if (!mounted) return;
      setState(() {
        _jobs = jobs;
        _earnings = (response['earnings'] as num).toDouble();
        _loading = false;
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _loading = false;
        });
      }
    } on FormatException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message;
          _loading = false;
        });
      }
    } on TypeError catch (_) {
      if (mounted) {
        setState(() {
          _error = 'The server returned invalid job data.';
          _loading = false;
        });
      }
    }
  }

  Future<void> _advance(_RiderJob job, String status) async {
    setState(() {
      _updatingJob = job.id;
      _error = null;
    });
    try {
      await _api.post('/rider/jobs/${job.id}/status', data: {'status': status});
      await _loadJobs();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _updatingJob = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (_loading && _jobs.isEmpty && _error == null) {
      return Center(child: CircularProgressIndicator(color: c.orange));
    }

    return RefreshIndicator(
      onRefresh: _loadJobs,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'My jobs',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            'Your assigned work and completed jobs.',
            style: TextStyle(color: c.muted),
          ),
          const SizedBox(height: 16),
          AppCard(
            featured: true,
            child: Row(
              children: [
                Icon(
                  Icons.account_balance_wallet_outlined,
                  color: c.orangeText,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Total earnings',
                    style: TextStyle(color: c.muted),
                  ),
                ),
                Text(
                  '${_earnings.toStringAsFixed(2)} PHP',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 14),
            ErrorBanner(_error!),
          ],
          if (_loading && _jobs.isNotEmpty) ...[
            const SizedBox(height: 12),
            const LinearProgressIndicator(),
          ],
          if (_jobs.isEmpty && _error == null) ...[
            const SizedBox(height: 24),
            const EmptyState(
              icon: Icons.work_outline,
              title: 'No jobs yet',
              message: 'Accepted requests and completed jobs will appear here.',
            ),
          ],
          for (final job in _jobs) ...[
            const SizedBox(height: 14),
            _JobCard(
              job: job,
              canAccept: false,
              updatingJob: _updatingJob == job.id,
              onAdvance: (status) => _advance(job, status),
            ),
          ],
        ],
      ),
    );
  }
}

class _JobCard extends StatelessWidget {
  const _JobCard({
    required this.job,
    required this.canAccept,
    this.acting = false,
    this.updatingJob = false,
    this.onAccept,
    this.onDecline,
    this.onAdvance,
  });

  final _RiderJob job;
  final bool canAccept;
  final bool acting;
  final bool updatingJob;
  final VoidCallback? onAccept;
  final VoidCallback? onDecline;
  final ValueChanged<String>? onAdvance;

  BadgeTone get _statusTone {
    if (job.status == 'completed') return BadgeTone.ok;
    if (job.status == 'cancelled') return BadgeTone.bad;
    if (job.status == 'pending') return BadgeTone.warn;
    return BadgeTone.live;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '#${job.id} · ${job.category}',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (!canAccept || onAdvance != null)
                StatusBadge(job.statusLabel, tone: _statusTone),
            ],
          ),
          const SizedBox(height: 12),
          Text(job.instructions, style: TextStyle(color: c.text2)),
          const SizedBox(height: 12),
          _AddressLine(label: 'Pickup', address: job.pickupAddress),
          const SizedBox(height: 6),
          _AddressLine(label: 'Deliver to', address: job.dropoffAddress),
          if (job.itemBudget != null) ...[
            const SizedBox(height: 8),
            Text(
              'Item budget: ${job.itemBudget!.toStringAsFixed(2)} PHP',
              style: TextStyle(color: c.text2),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            'Your fee: ${job.serviceFee.toStringAsFixed(2)} PHP',
            style: TextStyle(color: c.orangeText, fontWeight: FontWeight.w700),
          ),
          if (job.customerName != null) ...[
            const SizedBox(height: 8),
            Text(
              'Customer: ${job.customerName}${job.customerPhone == null ? '' : ' · ${job.customerPhone}'}',
              style: TextStyle(color: c.text2),
            ),
          ],
          if (onAccept != null || onDecline != null) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: canAccept && !acting ? onAccept : null,
                    child: acting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Accept'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    onPressed: acting ? null : onDecline,
                    child: const Text('Decline'),
                  ),
                ),
              ],
            ),
          ],
          if (job.nextStatuses.isNotEmpty) ...[
            const SizedBox(height: 14),
            for (final next in job.nextStatuses) ...[
              PrimaryButton(
                label: next['label']!,
                busy: updatingJob,
                onPressed: updatingJob
                    ? null
                    : () => onAdvance?.call(next['status']!),
              ),
              const SizedBox(height: 8),
            ],
          ],
        ],
      ),
    );
  }
}

class _AddressLine extends StatelessWidget {
  const _AddressLine({required this.label, required this.address});

  final String label;
  final String address;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 74,
          child: Text(label, style: TextStyle(color: c.muted)),
        ),
        Expanded(child: Text(address)),
      ],
    );
  }
}
