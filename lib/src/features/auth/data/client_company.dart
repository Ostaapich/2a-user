import 'auth_provider.dart';

extension ClientCompany on AuthState {
  // Login and /auth/me identify the company independently of client codes.
  Object? get agentId {
    final agent = clientData?['agent'];
    return clientData?['agentId'] ?? (agent is Map ? agent['id'] : null);
  }

  bool get is2aAgent {
    if (!isLoggedIn) return false;
    final id = agentId;
    if (id != null) return id == 1;
    final agent = clientData?['agent'];
    return agent is Map && agent['domain'] == '2a-logistic.ru';
  }
}
