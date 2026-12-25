import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/github_pr.dart';
import '../services/github_service.dart';
import '../services/secret_store.dart';

final githubServiceProvider = Provider<GitHubService>((ref) {
  return GitHubService();
});

final hasGitHubTokenProvider = FutureProvider<bool>((ref) async {
  return (await SecretStore.read(SecretStore.github)).isNotEmpty;
});

final githubPRsProvider = FutureProvider<List<GitHubPR>>((ref) async {
  final service = ref.watch(githubServiceProvider);
  return await service.fetchActivePRs();
});

final userRepositoriesProvider = FutureProvider<List<GitHubRepoItem>>((ref) async {
  final service = ref.watch(githubServiceProvider);
  return await service.fetchUserRepositories();
});
