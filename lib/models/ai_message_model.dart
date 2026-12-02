enum AiRole { user, assistant }

class AiMessage {
  const AiMessage({
    required this.role,
    required this.text,
    this.isError = false,
  });

  final AiRole role;
  final String text;
  final bool isError;
}