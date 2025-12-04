// lib/views/auth/register_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../utils/routes.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});
  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  final _phone = TextEditingController();
  final _username = TextEditingController();
  bool _loading = false;
  bool _accepItems = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _pass.dispose();
    _phone.dispose();
    _username.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);

//paleta de colores (mover a theme mas tarde)
    const primary = Color(0xFF4338CA);
    // const primaryDark = Color(0xFF312E81);
    const secondary = Color(0xFFF3F4F6);
    const textMain = Color(0xFF111827);
    const textMuted = Color(0xFF6A688B);

    return Scaffold(
      backgroundColor: secondary,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: Icon(
              Icons.arrow_back_ios_new,
              color: textMain,
            )),
      ),
      body: SafeArea(
          child: SingleChildScrollView(
        padding: EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: 48),
            Text(
              'Crear una cuenta',
              style: TextStyle(
                  color: textMain, fontSize: 28, fontWeight: FontWeight.w600),
            ),
            SizedBox(height: 8),
            Text(
              'Regístrate para continuar',
              style: TextStyle(
                color: textMuted,
                fontSize: 16,
              ),
            ),
            SizedBox(height: 32),
            _buildTextField(
              controller: _name,
              hint: 'Nombre completo',
              icon: Icons.person_outline,
              textMain: textMain,
              textMuted: textMuted,
            ),
            SizedBox(height: 16),
            _buildTextField(
                controller: _email,
                hint: 'Correo electrónico',
                icon: Icons.email_outlined,
                keyboardType: TextInputType.emailAddress,
                textMain: textMain,
                textMuted: textMuted),
            SizedBox(height: 16),
            _buildTextField(
                controller: _phone,
                hint: 'Teléfono',
                icon: Icons.phone_outlined,
                keyboardType: TextInputType.phone,
                textMain: textMain,
                textMuted: textMuted),
            SizedBox(height: 16),
            _buildTextField(
                controller: _username,
                hint: 'Nombre de usuario',
                icon: Icons.account_circle_outlined,
                textMain: textMain,
                textMuted: textMuted),
            SizedBox(height: 16),
            _buildTextField(
                controller: _pass,
                hint: 'Contraseña',
                icon: Icons.lock_outline,
                isPasswprd: true,
                textMain: textMain,
                textMuted: textMuted),
            SizedBox(height: 24),

//AQUI ES DONDE SE HACEN LOS TERMINOS Y CONDICIONES
            Theme(
                data: Theme.of(context).copyWith(
                  unselectedWidgetColor: textMuted,
                ),
                child: CheckboxListTile(
                  value: _accepItems,
                  onChanged: (value) =>
                      setState(() => _accepItems = value ?? false),
                  title: Text.rich(
                    TextSpan(
                      text: 'Acepto los ',
                      style: TextStyle(color: textMuted),
                      children: [
                        TextSpan(
                          text: 'Términos y Condiciones',
                          style: TextStyle(
                            color: primary,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                        TextSpan(
                          text: ' y la ',
                          style: TextStyle(color: textMuted),
                        ),
                        TextSpan(
                          text: 'Política de Privacidad',
                          style: TextStyle(
                            color: primary,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                      ],
                    ),
                  ),
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                )),
            SizedBox(height: 24),

            ElevatedButton(
              onPressed: (!_accepItems || _loading)
                  ? null
                  : () async {
                      if (!mounted) return;
                      setState(() => _loading = true);

                      final ok = await auth.signUpFull(
                        name: _name.text.trim(),
                        email: _email.text.trim(),
                        password: _pass.text.trim(),
                        phone: _phone.text.trim(),
                        username: _username.text.trim(),
                        role: 'client',
                      );

                      if (!mounted) return;
                      setState(() => _loading = false);

                      if (ok) {
                        if (!mounted) return;
                        Navigator.of(context).pushReplacementNamed(Routes.main);
                      } else {
                        if (!mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                              content: Text(
                                  auth.lastError ?? 'Error al registrarse')),
                        );
                      }
                    },
              style: ElevatedButton.styleFrom(
                backgroundColor: primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 0,
                disabledBackgroundColor: primary.withOpacity(0.6),
              ),
              child: _loading
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    )
                  : const Text(
                      'Crear cuenta',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
            ),

            const SizedBox(height: 24),

            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '¿Ya tienes una cuenta? ',
                  style: TextStyle(color: textMuted, fontSize: 14),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(
                    'Iniciar sesión',
                    style: TextStyle(
                      color: primary,
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                    ),
                  ),
                ),
                SizedBox(height: 32),
              ],
            )
          ],
        ),
      )),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    required Color textMain,
    required Color textMuted,
    bool isPasswprd = false,
    TextInputType? keyboardType,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: TextField(
        controller: controller,
        obscureText: isPasswprd,
        keyboardType: keyboardType,
        style: TextStyle(
          color: textMain,
        ),
        decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: textMuted),
            prefixIcon: Icon(
              icon,
              color: textMuted,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
            filled: true,
            fillColor: Colors.white,
            contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 16)),
      ),
    );
  }
}
