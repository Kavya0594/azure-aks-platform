from pathlib import Path

ROOT = Path(__file__).parents[1]


def read(relative):
    return (ROOT / relative).read_text(encoding="utf-8")


def test_aks_enables_workload_identity_and_oidc():
    source = read("infra/modules/aks/main.tf")
    assert "oidc_issuer_enabled     = true" in source
    assert "workload_identity_enabled = true" in source
    assert "azure_rbac_enabled = true" in source
    assert 'network_policy      = "cilium"' in source
    assert 'network_data_plane  = "cilium"' in source


def test_aks_uses_separate_system_and_user_pools():
    source = read("infra/modules/aks/main.tf")
    assert 'name                         = "system"' in source
    assert 'name                  = "userpool"' in source
    assert 'only_critical_addons_enabled = true' in source


def test_acr_and_keyvault_permissions_are_least_privilege():
    source = read("infra/main.tf")
    assert 'role_definition_name = "AcrPull"' in source
    assert 'role_definition_name = "Key Vault Secrets User"' in source
    assert "admin_enabled       = false" in source


def test_helm_workload_has_security_probes_and_resource_requests():
    deployment = read("platform/helm/platform-api/templates/deployment.yaml")
    assert "runAsNonRoot: true" in deployment
    assert "allowPrivilegeEscalation: false" in deployment
    assert "readOnlyRootFilesystem: true" in deployment
    assert "livenessProbe:" in deployment and "readinessProbe:" in deployment
    assert "resources:" in deployment


def test_helm_chart_has_hpa_pdb_and_network_policy():
    chart = ROOT / "platform/helm/platform-api/templates"
    assert (chart / "hpa.yaml").exists()
    assert (chart / "pdb.yaml").exists()
    assert (chart / "networkpolicy.yaml").exists()


def test_gitops_application_uses_self_heal_and_prune():
    app = read("platform/argocd/application.yaml")
    assert "selfHeal: true" in app
    assert "prune: true" in app
    assert "CreateNamespace=true" in app
