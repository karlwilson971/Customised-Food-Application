import 'package:material_ui/material_ui.dart';

import '../../state/meal_prep_store.dart';
import '../../theme/app_theme.dart';

/// Mobile Home & Login Page where users choose to log in as a Customer or a Kitchen.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  AppRole _selectedRole = AppRole.customer;
  bool _isSignUp = false;
  bool _obscurePassword = true;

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
            : kitchens.firstWhere((k) => k.id == chosenKitchenId).name);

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
    } else if (role == AppRole.cloudKitchen) {
      final kitchen = store.kitchens.first;
      store.signIn(
        email: 'ops@greenflamekitchen.com',
        name: kitchen.name,
        role: AppRole.cloudKitchen,
        kitchenId: kitchen.id,
      );
    } else {
      store.signIn(
        email: 'ai-ops@macroprep.app',
        name: 'MacroPrep Ops Lead',
        role: AppRole.operations,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = MealPrepScope.of(context);
    final kitchens = store.kitchens;
    final kitchenId = _selectedKitchenId ?? kitchens.first.id;
    final isCustomer = _selectedRole == AppRole.customer;

    return Scaffold(
      backgroundColor: AppColors.canvas,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 32),
          children: [
            // Branded Home Hero
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.primary, AppColors.primaryDark],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.25),
                          ),
                        ),
                        child: const Icon(
                          Icons.restaurant_menu_rounded,
                          color: Colors.white,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'MacroPrep',
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                                letterSpacing: -0.4,
                              ),
                            ),
                            Text(
                              'Custom Meal Middle-Agent',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFFCCFBF1),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Custom meals, cooked to your exact macros.',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Choose whether you are ordering as a Customer or fulfilling orders as a partner Kitchen.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: Color(0xFFE6FFFA),
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Role Selector Cards
            const Text(
              'Continue as',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _RoleChoiceCard(
                    title: 'Customer',
                    subtitle: 'Build meals, condiments & macros',
                    icon: Icons.person_rounded,
                    selected: isCustomer,
                    onTap: () =>
                        setState(() => _selectedRole = AppRole.customer),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _RoleChoiceCard(
                    title: 'Kitchen',
                    subtitle: 'Review, quote or suggest swaps',
                    icon: Icons.soup_kitchen_rounded,
                    selected: !isCustomer,
                    onTap: () =>
                        setState(() => _selectedRole = AppRole.cloudKitchen),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Sign In / Create Account Card
            SurfaceCard(
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _isSignUp
                                ? 'Create ${isCustomer ? 'Customer' : 'Kitchen'} Account'
                                : '${isCustomer ? 'Customer' : 'Kitchen'} Sign In',
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: isCustomer
                                ? AppColors.acceptedBg
                                : AppColors.pendingBg,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            isCustomer ? 'Customer' : 'Partner Kitchen',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: isCustomer
                                  ? AppColors.primary
                                  : AppColors.pending,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (!isCustomer) ...[
                      DropdownButtonFormField<String>(
                        initialValue: kitchenId,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Select Kitchen / Restaurant',
                          prefixIcon: Icon(Icons.storefront_rounded, size: 20),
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
                      const SizedBox(height: 12),
                    ],
                    if (_isSignUp) ...[
                      TextFormField(
                        controller: _nameController,
                        textCapitalization: TextCapitalization.words,
                        decoration: InputDecoration(
                          labelText: isCustomer
                              ? 'Full Name'
                              : 'Chef / Manager Name',
                          prefixIcon: const Icon(Icons.badge_outlined, size: 20),
                        ),
                        validator: (v) {
                          if (_isSignUp && (v == null || v.trim().isEmpty)) {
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
                      decoration: InputDecoration(
                        labelText: 'Email Address',
                        hintText: isCustomer
                            ? 'you@example.com'
                            : 'orders@yourkitchen.com',
                        prefixIcon: const Icon(Icons.email_outlined, size: 20),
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
                      obscureText: _obscurePassword,
                      decoration: InputDecoration(
                        labelText: 'Password',
                        prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
                        suffixIcon: IconButton(
                          onPressed: () => setState(
                            () => _obscurePassword = !_obscurePassword,
                          ),
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            size: 20,
                          ),
                        ),
                      ),
                      validator: (v) {
                        if (v == null || v.length < 6) {
                          return 'At least 6 characters';
                        }
                        return null;
                      },
                    ),
                    if (isCustomer && _isSignUp) ...[
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _addressController,
                        decoration: const InputDecoration(
                          labelText: 'Delivery Address',
                          hintText: 'Street, Apt, Neighborhood',
                          prefixIcon:
                              Icon(Icons.location_on_outlined, size: 20),
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _submitAuth,
                        child: Text(
                          _isSignUp
                              ? 'Create ${isCustomer ? 'Customer' : 'Kitchen'} Account'
                              : 'Sign In as ${isCustomer ? 'Customer' : 'Kitchen'}',
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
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
            const SizedBox(height: 18),

            // One-tap instant demo login for both roles
            const Center(
              child: Text(
                'Quick 1-Tap Demo Access',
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
            const SizedBox(height: 8),
            Center(
              child: TextButton.icon(
                onPressed: () => _quickDemoSignIn(AppRole.operations),
                icon: const Icon(Icons.smart_toy_outlined, size: 16),
                label: const Text(
                  'AI Operations Admin Login',
                  style: TextStyle(fontSize: 12.5),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoleChoiceCard extends StatelessWidget {
  const _RoleChoiceCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFF0FDFA) : AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.border,
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: selected ? AppColors.primary : AppColors.canvas,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    icon,
                    size: 19,
                    color: selected ? Colors.white : AppColors.textSecondary,
                  ),
                ),
                const Spacer(),
                Icon(
                  selected
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: 19,
                  color: selected ? AppColors.primary : AppColors.textMuted,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: selected ? AppColors.primaryDark : AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              subtitle,
              style: const TextStyle(
                fontSize: 11.5,
                color: AppColors.textSecondary,
                height: 1.3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
