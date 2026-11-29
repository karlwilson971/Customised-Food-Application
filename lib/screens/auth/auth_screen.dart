import 'package:material_ui/material_ui.dart';

import '../../state/meal_prep_store.dart';
import '../../theme/app_theme.dart';

/// Role-based Customer & Cloud Kitchen Sign-In / Registration screen.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  AppRole _selectedRole = AppRole.customer;
  bool _isSignUp = false;

  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _addressController = TextEditingController();
  String? _selectedKitchenId;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  void _submitAuth() {
    if (!_formKey.currentState!.validate()) return;
    final store = MealPrepScope.read(context);
    final kitchens = store.kitchens;
    final chosenKitchenId = _selectedKitchenId ?? kitchens.first.id;

    final displayName = _nameController.text.trim().isNotEmpty
        ? _nameController.text.trim()
        : (_selectedRole == AppRole.customer
            ? _emailController.text.split('@').first
            : kitchens
                .firstWhere((k) => k.id == chosenKitchenId)
                .name);

    store.signIn(
      email: _emailController.text,
      name: displayName,
      role: _selectedRole,
      deliveryAddress: _addressController.text,
      kitchenId: _selectedRole == AppRole.cloudKitchen ? chosenKitchenId : null,
    );
  }

  void _quickDemoSignIn(AppRole role) {
    final store = MealPrepScope.read(context);
    if (role == AppRole.customer) {
      store.signIn(
        email: 'alex.rivera@macroprep.app',
        name: 'Alex Rivera',
        role: AppRole.customer,
        deliveryAddress: '742 Evergreen Terrace, Apt 4B',
      );
    } else {
      final kitchen = store.kitchens.first;
      store.signIn(
        email: 'ops@greenflamekitchen.com',
        name: kitchen.name,
        role: AppRole.cloudKitchen,
        kitchenId: kitchen.id,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = MealPrepScope.of(context);
    final kitchens = store.kitchens;
    final kitchenId = _selectedKitchenId ?? kitchens.first.id;

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 32),
          children: [
            const Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor: AppColors.primary,
                  child: Icon(
                    Icons.local_fire_department_rounded,
                    color: Colors.white,
                  ),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'MacroPrep',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        'Custom meal prep & cloud kitchen network',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            SurfaceCard(
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _isSignUp ? 'Create Account' : 'Sign In',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    SegmentedButton<AppRole>(
                      segments: const [
                        ButtonSegment(
                          value: AppRole.customer,
                          label: Text('Customer'),
                          icon: Icon(Icons.person_outline_rounded, size: 17),
                        ),
                        ButtonSegment(
                          value: AppRole.cloudKitchen,
                          label: Text('Cloud Kitchen'),
                          icon: Icon(Icons.soup_kitchen_outlined, size: 17),
                        ),
                      ],
                      selected: {_selectedRole},
                      onSelectionChanged: (values) =>
                          setState(() => _selectedRole = values.first),
                    ),
                    const SizedBox(height: 14),
                    if (_isSignUp || _selectedRole == AppRole.customer) ...[
                      TextFormField(
                        controller: _nameController,
                        textCapitalization: TextCapitalization.words,
                        decoration: InputDecoration(
                          labelText: _selectedRole == AppRole.customer
                              ? 'Full Name'
                              : 'Operator / Chef Name',
                        ),
                        validator: (v) {
                          if (_isSignUp &&
                              (v == null || v.trim().isEmpty)) {
                            return 'Enter your name';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                    ],
                    TextFormField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                        labelText: 'Email Address',
                        hintText: 'you@example.com',
                      ),
                      validator: (v) {
                        if (v == null || !v.contains('@')) {
                          return 'Enter a valid email';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _passwordController,
                      obscureText: true,
                      decoration: const InputDecoration(labelText: 'Password'),
                      validator: (v) {
                        if (v == null || v.length < 6) {
                          return 'At least 6 characters';
                        }
                        return null;
                      },
                    ),
                    if (_selectedRole == AppRole.customer && _isSignUp) ...[
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _addressController,
                        decoration: const InputDecoration(
                          labelText: 'Delivery Address',
                          hintText: 'Street, Apt, Neighborhood',
                        ),
                      ),
                    ],
                    if (_selectedRole == AppRole.cloudKitchen) ...[
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: kitchenId,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Partner Cloud Kitchen',
                        ),
                        items: kitchens
                            .map(
                              (k) => DropdownMenuItem(
                                value: k.id,
                                child: Text(
                                  k.name,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (v) =>
                            setState(() => _selectedKitchenId = v),
                      ),
                    ],
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _submitAuth,
                        child: Text(
                          _isSignUp
                              ? 'Create ${_selectedRole.label} Account'
                              : 'Sign In as ${_selectedRole.label}',
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Center(
                      child: TextButton(
                        onPressed: () => setState(() => _isSignUp = !_isSignUp),
                        child: Text(
                          _isSignUp
                              ? 'Already have an account? Sign In'
                              : 'New to MacroPrep? Create Account',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Center(
              child: Text(
                'Quick Demo Access',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _quickDemoSignIn(AppRole.customer),
                    icon: const Icon(Icons.person_rounded, size: 17),
                    label: const Text('Demo Customer'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _quickDemoSignIn(AppRole.cloudKitchen),
                    icon: const Icon(Icons.soup_kitchen_rounded, size: 17),
                    label: const Text('Demo Kitchen'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
