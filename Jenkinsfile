// Chaîne CI/CD DevSecOps : tests -> qualité -> build -> scan sécurité -> push -> déploiement k3s
pipeline {
  agent { label "linux-docker" }

  options {
    buildDiscarder(logRotator(numToKeepStr: "20"))
    disableConcurrentBuilds()
    timeout(time: 30, unit: "MINUTES")
  }

  // Jenkins interroge GitHub toutes les 2 minutes (pas besoin d'exposer Jenkins à Internet)
  triggers { pollSCM("H/2 * * * *") }

  environment {
    IMAGE = "docker.io/ajigoulah/devsecops-demo"   // compte Docker Hub
    TAG   = "${BUILD_NUMBER}"
    APP_URL = "http://127.0.0.1:30080"
  }

  stages {
    stage("Tests") {
      steps {
        sh "python3 -m venv .venv"
        sh ".venv/bin/pip install -q -r requirements-dev.txt"
        sh ".venv/bin/python -m pytest --junitxml=tests.xml --cov=app --cov-report=xml"
      }
      post { always { junit "tests.xml" } }
    }

    stage("SonarQube") {
      steps {
        withSonarQubeEnv("SonarQube") {
          sh "sonar-scanner"
        }
        timeout(time: 5, unit: "MINUTES") {
          waitForQualityGate abortPipeline: true
        }
      }
    }

    stage("Build") {
      steps {
        sh 'docker build --pull -t "$IMAGE:$TAG" .'
      }
    }

    stage("Scan Trivy") {
      steps {
        // 1) rapport complet archivé (ne bloque pas)
        sh 'trivy image --no-progress --scanners vuln --format table -o trivy-report.txt "$IMAGE:$TAG"'
        // 2) contrôle bloquant : faille HIGH ou CRITICAL qui a un correctif = pipeline rouge
        sh 'trivy image --no-progress --scanners vuln --exit-code 1 --ignore-unfixed --severity HIGH,CRITICAL "$IMAGE:$TAG"'
      }
      post { always { archiveArtifacts artifacts: "trivy-report.txt", allowEmptyArchive: true } }
    }

    stage("Push Docker Hub") {
      steps {
        withCredentials([usernamePassword(credentialsId: "docker-registry",
                         usernameVariable: "REG_USER", passwordVariable: "REG_PASS")]) {
          sh '''
            set +x
            echo "$REG_PASS" | docker login -u "$REG_USER" --password-stdin
            docker push "$IMAGE:$TAG"
            docker logout
          '''
        }
      }
    }

    stage("Deploy k3s") {
      steps {
        withCredentials([file(credentialsId: "kubeconfig-lab", variable: "KUBECONFIG")]) {
          sh '''
            sed -e "s|IMAGE_PLACEHOLDER|$IMAGE:$TAG|g" -e "s|VERSION_PLACEHOLDER|$TAG|g" \
              kubernetes/deployment.yaml | kubectl -n demo apply -f -
            kubectl -n demo apply -f kubernetes/service.yaml
            kubectl -n demo annotate deployment/web kubernetes.io/change-cause="build $TAG" --overwrite
            kubectl -n demo rollout status deployment/web --timeout=120s
          '''
        }
      }
      post {
        // Version défectueuse : les nouveaux pods ne deviennent jamais prêts -> retour à la version précédente
        failure {
          withCredentials([file(credentialsId: "kubeconfig-lab", variable: "KUBECONFIG")]) {
            sh '''
              echo "Déploiement en échec : rollback automatique vers la version précédente"
              if kubectl -n demo rollout undo deployment/web; then
                kubectl -n demo rollout status deployment/web --timeout=120s || true
                kubectl -n demo rollout history deployment/web || true
              else
                echo "Pas de version précédente à restaurer (premier déploiement)"
              fi
            '''
          }
        }
      }
    }

    stage("Vérification") {
      steps {
        sh 'curl -fsS "$APP_URL/health" && echo && curl -fsS "$APP_URL/"'
      }
    }
  }

  post {
    always {
      sh 'docker image rm "$IMAGE:$TAG" >/dev/null 2>&1 || true'
    }
  }
}
