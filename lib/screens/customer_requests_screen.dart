import 'package:flutter/material.dart';

import '../api.dart';
import '../theme/app_theme.dart';
import '../widgets/ui.dart';

class _ServiceCategory {
  const _ServiceCategory({
    required this.id,
    required this.name,
    required this.description,
    required this.baseFee,
    required this.requiresPurchase,
  });

  final int id;
  final String name;
  final String description;
  final double baseFee;
  final bool requiresPurchase;

  factory _ServiceCategory.fromJson(Map<String, dynamic> json) =>
      _ServiceCategory(
        id: json['id'] as int,
        name: json['name'] as String,
        description: (json['description'] ?? '') as String,
        baseFee: (json['base_fee'] as num).toDouble(),
        requiresPurchase: json['requires_purchase'] as bool,
      );
}

class CustomerNewRequestScreen extends StatefulWidget {
  const CustomerNewRequestScreen({super.key, required this.onCreated});

  final VoidCallback onCreated;

  @override
  State<CustomerNewRequestScreen> createState() =>
      _CustomerNewRequestScreenState();
}

class _CustomerNewRequestScreenState extends State<CustomerNewRequestScreen> {
  final _formKey = GlobalKey<FormState>();
  final _instructions = TextEditingController();
  final _pickupAddress = TextEditingController();
  final _dropoffAddress = TextEditingController();
  final _itemBudget = TextEditingController();
  final _api = ApiClient.instance;

  List<_ServiceCategory> _categories = [];
  int? _categoryId;
  bool _loading = true;
  bool _submitting = false;
  String? _error;

  _ServiceCategory? get _selectedCategory {
    for (final category in _categories) {
      if (category.id == _categoryId) return category;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  @override
  void dispose() {
    _instructions.dispose();
    _pickupAddress.dispose();
    _dropoffAddress.dispose();
    _itemBudget.dispose();
    super.dispose();
  }

  Future<void> _loadCategories() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final response = await _api.get('/customer/categories');
      final raw = response['categories'];
      if (raw is! List) {
        throw const FormatException('Unexpected category response.');
      }
      final categories = raw
          .map(
            (item) => _ServiceCategory.fromJson(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList();
      if (!mounted) return;
      setState(() {
        _categories = categories;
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
          _error = 'The server returned invalid service categories.';
          _loading = false;
        });
      }
    }
  }

  String _formError(ApiException error) {
    if (error.fields.isEmpty) return error.message;
    return '${error.message} ${error.fields.values.first}';
  }

  Future<void> _submit() async {
    if (_submitting || !_formKey.currentState!.validate()) return;
    final category = _selectedCategory;
    if (category == null) return;

    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await _api.post(
        '/customer/requests',
        data: {
          'category_id': category.id,
          'instructions': _instructions.text.trim(),
          'pickup_address': _pickupAddress.text.trim(),
          'dropoff_address': _dropoffAddress.text.trim(),
          if (_itemBudget.text.trim().isNotEmpty)
            'item_budget': _itemBudget.text.trim(),
        },
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Request submitted successfully.')),
      );
      widget.onCreated();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = _formError(e));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (_loading) {
      return Center(child: CircularProgressIndicator(color: c.orange));
    }
    if (_categories.isEmpty && _error == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'No services are available right now.',
            textAlign: TextAlign.center,
            style: TextStyle(color: c.muted),
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'New request',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        Text(
          'Tell us what you need and where it goes.',
          style: TextStyle(color: c.muted),
        ),
        const SizedBox(height: 18),
        if (_error != null) ...[
          ErrorBanner(_error!),
          if (_categories.isEmpty) ...[
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: _loading ? null : _loadCategories,
              child: const Text('Try again'),
            ),
            const SizedBox(height: 12),
          ],
        ],
        if (_categories.isNotEmpty)
          AppCard(
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButtonFormField<int>(
                    initialValue: _categoryId,
                    decoration: const InputDecoration(labelText: 'Service'),
                    items: [
                      for (final category in _categories)
                        DropdownMenuItem(
                          value: category.id,
                          child: Text(category.name),
                        ),
                    ],
                    onChanged: _submitting
                        ? null
                        : (value) => setState(() {
                            _categoryId = value;
                            _error = null;
                          }),
                    validator: (value) =>
                        value == null ? 'Choose a service.' : null,
                  ),
                  if (_selectedCategory case final category?) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: c.surface3.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: c.line),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (category.description.isNotEmpty) ...[
                            Text(
                              category.description,
                              style: TextStyle(color: c.muted, height: 1.35),
                            ),
                            const SizedBox(height: 10),
                          ],
                          Row(
                            children: [
                              const Expanded(child: Text('Service fee')),
                              Text(
                                '${category.baseFee.toStringAsFixed(2)} PHP',
                                style: TextStyle(
                                  color: c.orangeText,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                          if (category.requiresPurchase) ...[
                            const SizedBox(height: 6),
                            Text(
                              'Item budget is separate from the service fee.',
                              style: TextStyle(color: c.muted, fontSize: 12),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _instructions,
                    enabled: !_submitting,
                    minLines: 2,
                    maxLines: 4,
                    maxLength: 1000,
                    decoration: const InputDecoration(
                      labelText: 'What do you need?',
                      hintText: 'Describe the errand for the rider',
                    ),
                    validator: (value) {
                      final text = value?.trim() ?? '';
                      if (text.length < 5) {
                        return 'Please add at least 5 characters.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _pickupAddress,
                    enabled: !_submitting,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Pickup / store location',
                      hintText: 'Where the rider goes first',
                    ),
                    validator: (value) {
                      final text = value?.trim() ?? '';
                      if (text.isEmpty) return 'Enter a pickup location.';
                      if (text.length > 255) {
                        return 'Keep the address under 256 characters.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _dropoffAddress,
                    enabled: !_submitting,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Delivery address',
                      hintText: 'House number, street, barangay',
                    ),
                    validator: (value) {
                      final text = value?.trim() ?? '';
                      if (text.isEmpty) return 'Enter a delivery address.';
                      if (text.length > 255) {
                        return 'Keep the address under 256 characters.';
                      }
                      return null;
                    },
                  ),
                  if (_selectedCategory?.requiresPurchase ?? false) ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _itemBudget,
                      enabled: !_submitting,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Item or bill budget (PHP)',
                        hintText: '0.00',
                      ),
                      validator: (value) {
                        final text = value?.trim() ?? '';
                        final budget = double.tryParse(text);
                        if (budget == null) {
                          return 'Enter the budget for this service.';
                        }
                        if (budget < 0 || budget > 50000) {
                          return 'Budget must be between 0 and 50,000 PHP.';
                        }
                        return null;
                      },
                    ),
                  ],
                  const SizedBox(height: 18),
                  PrimaryButton(
                    label: 'Submit request',
                    busy: _submitting,
                    onPressed: _submitting ? null : _submit,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _CustomerRequest {
  const _CustomerRequest({
    required this.id,
    required this.categoryName,
    required this.status,
    required this.statusLabel,
    required this.pickupAddress,
    required this.dropoffAddress,
    required this.instructions,
    required this.serviceFee,
    required this.itemBudget,
    required this.createdAt,
  });

  final int id;
  final String categoryName;
  final String status;
  final String statusLabel;
  final String pickupAddress;
  final String dropoffAddress;
  final String instructions;
  final double serviceFee;
  final double? itemBudget;
  final DateTime createdAt;

  factory _CustomerRequest.fromJson(Map<String, dynamic> json) {
    final category = Map<String, dynamic>.from(json['category'] as Map);
    return _CustomerRequest(
      id: json['id'] as int,
      categoryName: category['name'] as String,
      status: json['status'] as String,
      statusLabel: json['status_label'] as String,
      pickupAddress: json['pickup_address'] as String,
      dropoffAddress: json['dropoff_address'] as String,
      instructions: (json['instructions'] ?? '') as String,
      serviceFee: (json['service_fee'] as num).toDouble(),
      itemBudget: (json['item_budget'] as num?)?.toDouble(),
      createdAt: DateTime.parse(json['created_at'] as String),
    );
  }
}

class CustomerRequestsScreen extends StatefulWidget {
  const CustomerRequestsScreen({super.key, required this.onNewRequest});

  final VoidCallback onNewRequest;

  @override
  State<CustomerRequestsScreen> createState() => _CustomerRequestsScreenState();
}

class _CustomerRequestsScreenState extends State<CustomerRequestsScreen> {
  final _api = ApiClient.instance;
  List<_CustomerRequest> _requests = [];
  bool _loading = true;
  int? _cancellingRequest;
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
      final response = await _api.get('/customer/requests');
      final raw = response['requests'];
      if (raw is! List) {
        throw const FormatException('Unexpected requests response.');
      }
      final requests = raw
          .map(
            (item) => _CustomerRequest.fromJson(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList();
      if (!mounted) return;
      setState(() {
        _requests = requests;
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
          _error = 'The server returned invalid request data.';
          _loading = false;
        });
      }
    }
  }

  Future<void> _cancelRequest(_CustomerRequest request) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel request?'),
        content: const Text(
          'You can cancel only before a rider accepts it. This can’t be undone.',
        ),
        actionsAlignment: MainAxisAlignment.center,
        actionsOverflowAlignment: OverflowBarAlignment.center,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep request'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Cancel request'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true || _cancellingRequest != null) return;

    setState(() => _cancellingRequest = request.id);
    try {
      await _api.post('/customer/requests/${request.id}/cancel');
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Request cancelled.')));
      await _loadRequests();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
      await _loadRequests();
    } finally {
      if (mounted) setState(() => _cancellingRequest = null);
    }
  }

  String _dateLabel(DateTime date) {
    final local = date.toLocal();
    return '${local.day.toString().padLeft(2, '0')}/'
        '${local.month.toString().padLeft(2, '0')}/${local.year}';
  }

  BadgeTone _statusTone(String status) {
    if (status == 'completed') return BadgeTone.ok;
    if (status == 'cancelled') return BadgeTone.bad;
    if (status == 'pending') return BadgeTone.warn;
    return BadgeTone.live;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (_loading && _requests.isEmpty) {
      return Center(child: CircularProgressIndicator(color: c.orange));
    }

    return RefreshIndicator(
      onRefresh: _loadRequests,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'My requests',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(
            'Pull down to refresh and see the latest progress.',
            style: TextStyle(color: c.muted),
          ),
          const SizedBox(height: 18),
          if (_error != null) ...[
            ErrorBanner(_error!),
            OutlinedButton(
              onPressed: _loading ? null : _loadRequests,
              child: const Text('Try again'),
            ),
          ],
          if (_loading && _requests.isNotEmpty) const LinearProgressIndicator(),
          if (_requests.isEmpty && _error == null) ...[
            const SizedBox(height: 24),
            const EmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'No requests yet',
              message: 'Your errands will show up here after you submit one.',
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: widget.onNewRequest,
              icon: const Icon(Icons.add),
              label: const Text('Create a request'),
            ),
          ],
          for (final request in _requests) ...[
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '#${request.id} · ${request.categoryName}',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      StatusBadge(
                        request.statusLabel,
                        tone: _statusTone(request.status),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _RequestProgress(status: request.status),
                  const SizedBox(height: 16),
                  _RequestAddress(
                    icon: Icons.storefront_outlined,
                    label: 'PICKUP',
                    value: request.pickupAddress,
                  ),
                  const SizedBox(height: 10),
                  _RequestAddress(
                    icon: Icons.location_on_outlined,
                    label: 'DELIVER TO',
                    value: request.dropoffAddress,
                  ),
                  if (request.instructions.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      request.instructions,
                      style: TextStyle(color: c.text2, height: 1.35),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: c.surface3.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: c.line),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'COST BREAKDOWN',
                          style: TextStyle(
                            color: c.muted,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: _CostValue(
                                label: 'Service fee',
                                value:
                                    '${request.serviceFee.toStringAsFixed(2)} PHP',
                              ),
                            ),
                            if (request.itemBudget != null) ...[
                              const SizedBox(width: 12),
                              Expanded(
                                child: _CostValue(
                                  label: 'Item budget',
                                  value:
                                      '${request.itemBudget!.toStringAsFixed(2)} PHP',
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (request.itemBudget != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            'Item budget is separate from the service fee.',
                            style: TextStyle(color: c.muted, fontSize: 12),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Submitted ${_dateLabel(request.createdAt)}',
                    style: TextStyle(color: c.muted, fontSize: 12),
                  ),
                  if (request.status == 'pending') ...[
                    const SizedBox(height: 14),
                    OutlinedButton.icon(
                      onPressed: _cancellingRequest == null
                          ? () => _cancelRequest(request)
                          : null,
                      icon: _cancellingRequest == request.id
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Icon(Icons.close, color: c.red, size: 18),
                      label: Text(
                        _cancellingRequest == request.id
                            ? 'Cancelling...'
                            : 'Cancel request',
                        style: TextStyle(color: c.red),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: c.red.withValues(alpha: 0.45)),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

class _RequestProgress extends StatelessWidget {
  const _RequestProgress({required this.status});

  final String status;

  static const _steps = [
    'Received',
    'Accepted',
    'Picked up',
    'En route',
    'Done',
  ];
  static const _statuses = [
    'pending',
    'accepted',
    'picked_up',
    'in_transit',
    'completed',
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    if (status == 'cancelled') {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: c.red.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Icon(Icons.info_outline, color: c.red, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'This request was cancelled.',
                style: TextStyle(color: c.red, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      );
    }

    final currentStep = _statuses.indexOf(status);
    if (currentStep < 0) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'PROGRESS',
          style: TextStyle(
            color: c.muted,
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 22,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(99),
                  child: LinearProgressIndicator(
                    value: currentStep / (_steps.length - 1),
                    minHeight: 4,
                    color: c.orange,
                    backgroundColor: c.line,
                  ),
                ),
              ),
              Row(
                children: [
                  for (var index = 0; index < _steps.length; index++)
                    Expanded(
                      child: Center(
                        child: Container(
                          width: 18,
                          height: 18,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: index <= currentStep ? c.orange : c.surface,
                            border: Border.all(
                              color: index <= currentStep ? c.orange : c.line2,
                              width: 2,
                            ),
                          ),
                          child: index < currentStep
                              ? Icon(Icons.check, size: 11, color: c.ink)
                              : null,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 5),
        Row(
          children: [
            for (var index = 0; index < _steps.length; index++)
              Expanded(
                child: Text(
                  _steps[index],
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: TextStyle(
                    color: index == currentStep ? c.orangeText : c.muted,
                    fontSize: 10,
                    fontWeight: index == currentStep
                        ? FontWeight.w700
                        : FontWeight.w500,
                    height: 1.1,
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _RequestAddress extends StatelessWidget {
  const _RequestAddress({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: c.orangeText),
        const SizedBox(width: 9),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  color: c.muted,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                ),
              ),
              const SizedBox(height: 2),
              Text(value, style: TextStyle(color: c.text2, height: 1.3)),
            ],
          ),
        ),
      ],
    );
  }
}

class _CostValue extends StatelessWidget {
  const _CostValue({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: TextStyle(color: c.muted, fontSize: 12)),
        const SizedBox(height: 3),
        Text(
          value,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
        ),
      ],
    );
  }
}
