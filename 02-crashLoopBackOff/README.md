## **02 - CrashLoopBackOff**
CrashLoopBackOff means that the pod is stuck in a restart loop. <br />

**Crash** means that Kubernetes was able to successfully pull the image and start your container,
but then the container process keeps failing and crashing (container exited with an error). <br />

After a crash, unless defined otherwise in the pod restart policy (default is ``` restartPolicy: Always ```), Kubernetes automatically restarts it, the container crashes again for the same reason - we enter a crash **restart loop**. <br />

Kubernetes increases the **backoff** (waits longer) before each restart attempt - and that's what we call a **CrashLoopBackoff**. <br />

This indicates that something is wrong with the application or the configuration. <br />
### **What's happening? 🤷🏻‍♀️​**
<img src="../docs/crashloopbackoff.jpg" alt="crashloopbackoff" style="width:390px;height:230px;"/>
<br /> When you see a pod stuck in CrashLoopBackOff status with steadily increasing restart counts, it means your container is caught in an infinite loop of failures: <br /> 
the container starts, immediately crashes or exits with an error, Kubernetes automatically restarts it following its self-healing principles, the container crashes again for the same reason, <br /> Kubernetes waits progressively longer before each restart attempt (exponential backoff: 10 seconds, 20 seconds, 40 seconds, 80 seconds, up to maximum 5 minutes), and this cycle continues indefinitely until you intervene and fix the underlying cause preventing the container from running successfully. <br />

### **🔎 General Identification 🔍**
1) Get the name of the problematic pod
```
❯ kubectl get pods -n my_namespace                           
NAME                 READY   STATUS             RESTARTS        AGE
example-123-abc      0/1     CrashLoopBackOff   3 (41s ago)     66m
```
2) describe the pod and look for the exit code
```
❯ kubectl describe pod example-123-abc -n my_namespace 
```
3) in cases where exit code is not enough - get the logs
```
❯ kubectl logs example-123-abc -n my_namespace 
```
4) Now you should have enough information to know the cause - you can resolve it.
## Investigation Descision Tree
```mermaid
flowchart TD
    A[Pod in CrashLoopBackOff]:::start --> B[kubectl describe pod]:::action
    B --> C[kubectl logs pod]:::action

    C --> D{Exit Code?}

    D -->|137| E[OOMKilled → Memory Issue]:::error
    D -->|1| F{Check logs for error}
    D -->|2| G[Wrong Command / Args]:::error
    D -->|143| H[Liveness Probe Killing Container]:::error
    D -->|Other| I[General Application Failure]:::error

    F -->|Config error| F1[Misconfiguration]:::error
    F -->|Exception / stacktrace| F2[Bug in Code]:::error

    E --> Z[Increase Memory Limits / Requests]:::fix
    G --> Z2[Fix Command / Args]:::fix
    H --> Z3[Fix Liveness Probe]:::fix
    F1 --> Z4[Fix Config / Env]:::fix
    F2 --> Z5[Fix Code]:::fix
    I --> Z6[Investigate Logs Further]:::fix

    classDef start fill:#1e293b,color:#fff,stroke:#3b82f6;
    classDef action fill:#334155,color:#fff;
    classDef error fill:#7f1d1d,color:#fff;
    classDef fix fill:#064e3b,color:#fff;
```
---
### *Next, we are going to see some examle of cases and resolutions*
1) [Misconfigurations](#misconfigurations)
2) [The Memory Limits Are Too Low](#the-memory-limits-are-too-low)
3) [Bugs & Exceptions](#bugs--exceptions)
4) [Errors in the Liveness Probes](#errors-in-the-liveness-probes)
5) [Wrong Command Line Arguments](#wrong-command-line-arguments)

---
### **🛄​ Cases 🛄​**
---
### Misconfigurations

First thing you should do is get pod name  <br />
for example : 
```
~/workspace/kube/chaos-lab ❯ kubectl get pods -n student-app                            Py kube ○ minikube
NAME                         READY   STATUS             RESTARTS        AGE
flask-app-847b7dbd9d-55nht   1/1     Running            6 (8m13s ago)   148m
flask-app-847b7dbd9d-rjzlc   1/1     Running            5 (8m13s ago)   137m
spells-db-7b49b848bb-mbj9q   0/1     CrashLoopBackOff   3 (41s ago)     66m
```
I will describe the pod 
```
kubectl describe pod spells-db-7b49b848bb-mbj9q -n student-app 
```
we might see something like this
```
Name: spells-db-7b49b848bb-mbj9q
Namespace: student-app 
Last State: Terminated 
Reason: Error
Exit Code: 1 
```
*What is Exit Code 1?*
Exit Code 1 indicates that the container terminated due to an application error. This error often arises from runtime issues within the application code or misconfigured commands in the Pod specification.

*Why Do We Get This Error?*
Common causes for Exit Code 1 include:
* Application Errors: Errors in the application logic, such as unhandled exceptions or logical errors (e.g., division by zero).
* Invalid Command: If the command specified in the Pod configuration fails or points to a non-existent file or directory.
* Misconfigured Environment: Missing or incorrectly set environment variables that the application requires.

**Let's check the reason here**
We read the logs 
```
~/workspace/kube/chaos-lab ❯ kubectl logs spells-db-7b49b848bb-mbj9q -n student-app

2026-03-14 18:08:51+00:00 [Note] [Entrypoint]: Temporary server started.
'/var/lib/mysql/mysql.sock' -> '/var/run/mysqld/mysqld.sock'
2026-03-14 18:09:03+00:00 [Note] [Entrypoint]: Creating database spells_db
2026-03-14 18:09:03+00:00 [Note] [Entrypoint]: Creating user spells_user
2026-03-14 18:09:03+00:00 [Note] [Entrypoint]: Giving user spells_user access to schema spells_db
2026-03-14 18:09:03+00:00 [Note] [Entrypoint]: /usr/local/bin/docker-entrypoint.sh: running /docker-entrypoint-initdb.d/init.sql
ERROR 1524 (HY000) at line 109: Plugin 'mysql_native_password' is not loaded
```
Notice the error line from the logs
```
ERROR 1524 (HY000) at line 109: Plugin 'mysql_native_password' is not loaded
```
This indicates our **environment is misconfugured** - dependency mismatch  <br />
#### Fix
We can fix that by adding to our Dockerfile :
```dockerfile
RUN chmod 777 /etc/my.cnf

RUN sed -i '/^\[mysqld\]/a mysql_native_password=ON' /etc/my.cnf

RUN chmod 644 /etc/my.cnf
```
now, we would no longer be missing the plugin.

---
### The Memory Limits Are Too Low
Let's say the following pod is on CrashLoopBackOff
```
~/workspace/kube/chaos-lab ❯ kubectl get pods -n student-app                            Py kube ○ minikube
NAME                         READY   STATUS             RESTARTS        AGE
flask-app-847b7dbd9d-55nht   1/1     Running            6 (8m13s ago)   148m
flask-app-847b7dbd9d-rjzlc   1/1     Running            5 (8m13s ago)   137m
spells-db-6b59d84dc4-cwk4f   0/1     CrashLoopBackOff   3 (41s ago)     66m
```
I will describe the pod 
```
kubectl describe pod spells-db-6b59d84dc4-cwk4f -n student-app 
```
We might see something like this
```
Name: spells-db-6b59d84dc4-cwk4f 
Namespace: student-app 
Last State: Terminated 
Reason: OOMKilled 
Exit Code: 137 
Limits: cpu: 500m memory: 256Mi Requests: cpu: 100m memory: 128Mi 
```
**What Exit Code 137 Means?**
```
Exit code 137 = SIGKILL
```
In Kubernetes, that almost always means:  <br />
The container **exceeded its memory limit and was killed by the kernel (OOM Killer)**. <br />
if we look at the limits of the **[deployment](./broken-example/k8s/mysql-deploy.yaml)**, we see :
```yaml
    resources:
        requests:
        cpu: "100m"
        memory: "128Mi"
        limits:
        cpu: "500m"
        memory: "256Mi"
```
we are trying to run a MySQL container,  <br />
*MySQL 8.0 typically needs:*
* 300–500Mi minimum to initialize
* More if InnoDB buffer pool auto-sizes
 <br />

#### Fix
So, we would fix the **[deployment](./fixed-example/k8s/mysql-deploy.yaml)** as following: 

```yaml
    resources:
        requests:
        cpu: "100m"
        memory: "512Mi"
        limits:
        cpu: "500m"
        memory: "1Gi"
```
---

### Bugs & Exceptions
first thing you should do is get pod name  <br />
for example : 
```
~/workspace/kube/chaos-lab ❯ kubectl get pods -n student-app                            Py kube ○ minikube
NAME                         READY   STATUS             RESTARTS        AGE
flask-app-847b7dbd9d-rjzlc   0/1     CrashLoopBackOff   5 (8m13s ago)   137m
```
I will describe the pod 
```
kubectl describe pod flask-app-847b7dbd9d-rjzlc -n student-app 
```
We might see something like this
```
Name: flask-app-847b7dbd9d-rjzlc
Namespace: student-app 
Last State: Terminated 
Reason: Error
Exit Code: 1 
```
**Let's check the reason here**
We read the logs 
```
~/workspace/kube/chaos-lab ❯ kubectl logs flask-app-847b7dbd9d-rjzlc -n student-app
[2026-03-25 10:14:02 +0000] [1] [INFO] Starting gunicorn 21.2.0
[2026-03-25 10:14:02 +0000] [1] [INFO] Listening at: http://0.0.0.0:5000 (1)
[2026-03-25 10:14:02 +0000] [1] [INFO] Using worker: sync
[2026-03-25 10:14:02 +0000] [7] [INFO] Booting worker with pid: 7
[2026-03-25 10:14:02 +0000] [7] [ERROR] Exception in worker process
Traceback (most recent call last):
  File "/usr/local/lib/python3.11/site-packages/gunicorn/arbiter.py", line 609, in spawn_worker
    worker.init_process()
  File "/usr/local/lib/python3.11/site-packages/gunicorn/workers/base.py", line 134, in init_process
    self.load_wsgi()
  File "/usr/local/lib/python3.11/site-packages/gunicorn/workers/base.py", line 146, in load_wsgi
    self.wsgi = self.app.wsgi()
  File "/usr/local/lib/python3.11/site-packages/gunicorn/app/base.py", line 67, in wsgi
    self.callable = self.load()
  File "/usr/local/lib/python3.11/site-packages/gunicorn/app/wsgiapp.py", line 58, in load
    return self.load_wsgiapp()
  File "/usr/local/lib/python3.11/site-packages/gunicorn/app/wsgiapp.py", line 48, in load_wsgiapp
    return util.import_app(self.app_uri)
  File "/usr/local/lib/python3.11/site-packages/gunicorn/util.py", line 371, in import_app
    mod = importlib.import_module(module)
  File "/usr/local/lib/python3.11/importlib/__init__.py", line 126, in import_module
    return _bootstrap._gcd_import(name[level:], package, level)
  File "/app/app.py", line 49
    def home()
              ^
SyntaxError: expected ':'

[2026-03-25 10:14:02 +0000] [7] [INFO] Worker exiting (pid: 7)
[2026-03-25 10:14:02 +0000] [1] [ERROR] Worker (pid:7) exited with code 3
[2026-03-25 10:14:02 +0000] [1] [ERROR] Shutting down: Master
[2026-03-25 10:14:02 +0000] [1] [ERROR] Reason: Worker failed to boot.
```
Notice the error line from the logs
```
File "/app/app.py", line 49
    def home()
              ^
SyntaxError: expected ':'
```
This indicates a **bug in our application code**.  <br />
if we check app.py, we can see we have a syntax error here:
```python
@app.route("/")
def home()
    return render_template("home.html")
```
#### 👉 Missing colon : after def home()
**This causes:**
* Python fails at import time
* Gunicorn cannot start the app
* Container exits immediately → CrashLoopBackOff
<br />

#### Fix
We can fix that by fixing our app.py :
```python
@app.route("/"):
def home()
    return render_template("home.html")
```
<br />
And after that rebuilding the container, and restarting the deployment :

```
eval $(minikube docker-env)
docker build -t student-flask:latest app/
kubectl rollout restart deploy/flask-app -n student-app
```
---
### Errors in the Liveness Probes
first thing you should do is get pod name <br />
for example : 
```
chaos-lab ❯ kubectl get pods -n student-app                            
NAME                         READY   STATUS             RESTARTS        AGE
flask-app-847b7dbd9d-rjzlc   0/1     CrashLoopBackOff   5 (8m13s ago)   137m
```
I will describe the pod 
```
kubectl describe pod flask-app-847b7dbd9d-rjzlc -n student-app 
```
We might see something like this
```
Name:         flask-app-847b7dbd9d-rjzlc
Namespace:    student-app

Containers:
  flask:
    State:          Waiting
      Reason:       CrashLoopBackOff
    Last State:     Terminated
      Reason:       Error
      Exit Code:    143
      Started:      Tue, 26 Mar 2026 11:04:22 +0000
      Finished:     Tue, 26 Mar 2026 11:04:45 +0000
    Ready:          False
    Restart Count:  5

Liveness:     http-get http://:8080/health delay=15s timeout=1s period=10s #success=1 #failure=3

Events:
  Type     Reason     Age                 From     Message
  ----     ------     ----                ----     -------
  Normal   Started    2m (x5)             kubelet  Started container flask
  Warning  Unhealthy  90s (x15 over 2m)   kubelet  Liveness probe failed: Get "http://10.244.0.12:8080/health": dial tcp 10.244.0.12:8080: connect: connection refused
  Warning  Killing    90s (x5 over 2m)    kubelet  Container flask failed liveness probe, will be restarted
  Warning  BackOff    20s (x6 over 2m)    kubelet  Back-off restarting failed container
```
#### We can notice an important detail
```
Exit Code: 143
```
**Exit Code 143 = Terminated by Signal** <br />
*Meaning:* The container was terminated by an external signal (typically SIGTERM), <br />indicating that container was asked to shut down gracefully but may not have done so properly.<br />
we can also notice 
```
  Warning  Unhealthy  90s (x15 over 2m)   kubelet  Liveness probe failed: Get "http://10.244.0.12:8080/health": dial tcp 10.244.0.12:8080: connect: connection refused
  Warning  Killing    90s (x5 over 2m)    kubelet  Container flask failed liveness probe, will be restarted
  Warning  BackOff    20s (x6 over 2m)    kubelet  Back-off restarting failed container
```
liveness failure for some reason. <br />
let's investigate the logs
```
[2026-03-26 11:04:22 +0000] [1] [INFO] Starting gunicorn 21.2.0
[2026-03-26 11:04:22 +0000] [1] [INFO] Listening at: http://0.0.0.0:5000 (1)
[2026-03-26 11:04:22 +0000] [1] [INFO] Using worker: sync
[2026-03-26 11:04:22 +0000] [7] [INFO] Booting worker with pid: 7
[2026-03-26 11:04:45 +0000] [1] [INFO] Handling signal: term
[2026-03-26 11:04:45 +0000] [7] [INFO] Worker exiting (pid: 7)
[2026-03-26 11:04:45 +0000] [1] [INFO] Shutting down: Master
```
**Conclusion:**
```
[2026-03-26 11:04:45 +0000] [1] [INFO] Handling signal: term
```
*It is SIGTERM - meaning:* Kubernetes killed the container (not the app crashing).
Kubernetes killed the container (not the app crashing).<br />
second conclusion :
we can actually read the process from this: <br />
* App starts successfully
* Then receives SIGTERM
* Clean shutdown
* Restarts
That’s classic liveness probe kill.<br />
let's check the liveness probe in our **[deployment](./broken-example/k8s/flask-deployment.yaml)** :
```yaml
        livenessProbe:
          httpGet:
            path: /health
            port: 8080
          initialDelaySeconds: 15
```
now remember, we saw in the logs :
```
[2026-03-26 11:04:22 +0000] [1] [INFO] Listening at: http://0.0.0.0:5000 (1)
```
let's check our Dockerfile, we can see :
```dockerfile
EXPOSE 5000
CMD ["gunicorn", "--workers", "1", "--threads", "1", "-b", "0.0.0.0:5000", "app:app"]
```
Probe waits for the wrong port - The app listens on port 5000, not 8080.<br />
#### What Happens Internally
1) Container starts successfully
2) Gunicorn binds to port 5000
3) Liveness probe runs:
```
GET http://pod-ip:8080/health
```
4) Nothing listening on 8080
5) Probe fails
6) Kubernetes retries
7) After failureThreshold is reached → kubelet kills container
8) Restart loop begins → CrashLoopBackOff

#### Fix
we would fix the deployment to listen to the correct port 
```yaml
        livenessProbe:
          httpGet:
            path: /health
            port: 5000
          initialDelaySeconds: 15
```
And reapply it :
```bash
kubectl delete deployment flask-app -n student-app
kubectl apply -f k8s/flask-deployment.yaml
```
---
### Wrong Command Line Arguments
first thing you should do is get pod name
for example : 
```
chaos-lab ❯ kubectl get pods -n student-app                            
NAME                         READY   STATUS             RESTARTS        AGE
flask-app-847b7dbd9d-rjzlc   0/1     CrashLoopBackOff   5 (8m13s ago)   137m
```
I will describe the pod 
```
kubectl describe pod flask-app-847b7dbd9d-rjzlc -n student-app 
```
we might see something like this
```
Name:         flask-app-847b7dbd9d-rjzlc
Namespace:    student-app

Containers:
  flask:
    State:          Waiting
      Reason:       CrashLoopBackOff
    Last State:     Terminated
      Reason:       Error
      Exit Code:    2
      Started:      Tue, 26 Mar 2026 10:22:14 +0000
      Finished:     Tue, 26 Mar 2026 10:22:14 +0000
    Ready:          False
    Restart Count:  7

Events:
  Type     Reason     Age                 From     Message
  ----     ------     ----                ----     -------
  Normal   Started    1m (x7)             kubelet  Started container flask
  Warning  BackOff    20s (x10 over 1m)   kubelet  Back-off restarting failed container
```
**🧠 Important Detail**
```
Exit Code: 2
```
Exit code 2 typically means:
* Invalid CLI usage
* Argument parsing failure
* Bad flags
<br />
let's investigate the logs (kubectl logs), we can notice :
```
usage: gunicorn [OPTIONS] APP_MODULE
gunicorn: error: unrecognized arguments: --gilushka-flag
```
Container exits immediately.
* No Flask logs.
* No health probes.
* No server start.

Let's check the deployment, and search for the unrecognized argument ```gilushka-flag```
we can see :
```yaml
    spec:
      containers:
      - name: flask
        image: student-flask:latest
        command: ["gunicorn"]
        args:
          - "--workers"
          - "1"
          - "--threads"
          - "1"
          - "--gilushka-flag"
          - "-b"
          - "0.0.0.0:5000"
          - "app:app"
```
in general
* Gunicorn parses CLI arguments first.
* If invalid → exits with error → no server ever starts.
in here
* ```--gilushka-flag``` does not exist.
* Gunicorn exits immediately.
* Kubernetes restarts → CrashLoopBackOff.

This CrashLoopBackOff is caused by an invalid container entrypoint argument.<br /> Gunicorn fails during argument parsing and exits with code 2 before binding to the port.<br /> Since the process terminates immediately, Kubernetes continuously restarts it.<br />

#### Fix
solution - Remove the invalid argument : 
```yaml
    spec:
      containers:
      - name: flask
        image: student-flask:latest
        command: ["gunicorn"]
        args:
          - "--workers"
          - "1"
          - "--threads"
          - "1"
          - "-b"
          - "0.0.0.0:5000"
          - "app:app"
```
And reapply it :
```bash
kubectl delete deployment flask-app -n student-app
kubectl apply -f k8s/flask-deployment.yaml
```
