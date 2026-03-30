## **03 - Kubernetes Networking**
Kubernetes defaults to allowing all traffic to flow into and out of a pod – which could lead to performance issues (because you may end up flooding the network with unimportant traffic and depriving workloads of sufficient bandwidth) or security challenges (due to lack of pod isolation at the network transport level).<br /><br />
In most actual systems, we would need more specific definitions, in order to do that, we would use **Network Policies**.

<br />
<img src="../docs/networking-rules.png" alt="crashloopbackoff" style="width:430px;height:250px;"/>
<br />
In Kubernetes, a Network Policy is a type of rule that determines how pods communicate over the network. <br /> Network Policies can control traffic flows between pods and other resources within a cluster.<br /> They can also manage traffic between the pods inside a cluster and external endpoints.<br />
Like most other configuration resources in Kubernetes, Network Policies are defined using YAML code.<br />

#### *Note*
Network Policies rely on a Container **Network Interface (CNI) plugin** to manage network traffic. <br />
In order to use Network Policies you do need a CNI plugin to be present.<br />
You don’t need to specify a CNI plugin when configuring a Network Policy, but you must have it in your environment.<br />

## Kubernetes networking issues
Kubernetes networking issues can be challenging to debug. 
This guide provides systematic approaches to diagnose and resolve common networking problems including pod-to-pod communication, service connectivity, and external access issues.

## ✅ Common NetworkPolicy Problems (Real-World)

These are the most common causes of networking failures:

1. **Label mismatch (MOST COMMON BUG)**
2. Wrong namespaceSelector label
3. Service selector doesn’t match pod labels
4. Missing egress rule when policyTypes includes Egress
5. Forgetting that NetworkPolicies are deny-by-default once applied
6. Port restrictions blocking traffic
7. Applying policy to wrong pods via incorrect podSelector
8. CNI plugin does not support NetworkPolicy

## Troubleshooting kubernetes networking issues
## 🧠 How To Think Systematically

When debugging networking:

1. Is the pod running?
2. Can I port-forward?
3. Is ingress controller running?
4. Does Service have endpoints?
5. Are NetworkPolicies blocking traffic?
6. Is there an Egress deny?
7. Do labels actually match?

## Investigation Descision Tree
```mermaid
flowchart TD
    A[Cannot connect to app]:::start --> B{Can I port-forward directly to the pod?}

    B -->|No| B1[Application issue, not networking]:::error
    B -->|Yes| C[Check ingress controller and kube-proxy]:::action

    C --> D{Ingress / kube-proxy healthy?}
    D -->|No| D1[Fix ingress controller or kube-proxy]:::error
    D -->|Yes| E[Check Service and Endpoints]:::action

    E --> F{Service has endpoints?}
    F -->|No| F1[Service selector mismatch]:::error
    F -->|Yes| G[Check NetworkPolicies]:::action

    G --> H{Namespace / pod labels match policy selectors?}
    H -->|No| H1[Label mismatch in NetworkPolicy]:::error
    H -->|Yes| I{Traffic times out?}
    
    I -->|Yes| J[Likely NetworkPolicy drop]:::error
    I -->|No| K{Connection refused?}
    K -->|Yes| K1[App not listening / wrong port]:::error
    K -->|No| L[Check egress rules]:::action

    L --> M{policyTypes includes Egress with no rules?}
    M -->|Yes| M1[Egress blocked]:::error
    M -->|No| N{Port allowed in policy?}
    N -->|No| N1[Wrong port in NetworkPolicy]:::error
    N -->|Yes| O[Check DNS / external access / CNI support]:::info

    classDef start fill:#1e293b,color:#fff,stroke:#3b82f6;
    classDef action fill:#334155,color:#fff;
    classDef error fill:#7f1d1d,color:#fff;
    classDef info fill:#064e3b,color:#fff;
```

## Full Guide Examples 

1) [External Access Issues](#external-access-issues)
2) [Pod-to-Pod Communication](#pod-to-pod-communication)
3) [Egress Block](#egress-block)
4) [Bonus - Service issue](#bonus---service-issue)

## Before all
If I cannot connect to my app, first - verify that this is truly a networking issue.

### Test direct pod access

```bash
kubectl port-forward pod/flask-app-xyz 8080:5000 -n student-app
```

If this fails → the application is broken, not networking.<br />
If this works → continue troubleshooting networking.<br /><br />

Let's check the ingress and proxy<br />
run 
```
kubectl get pods -n kube-system
```
and look for the kube-proxy <br />
run
```
kubectl get pods -n ingress-nginx 
```
and see the ingress pod works.<br />
if both are fine - we start checking the NetworkPolicies.<br />
---
### **🛄​ Cases 🛄​**
---
## External Access Issues
let's say we have the [NetworkPolicy](./broken/k8s/label-mismatch.yaml).
we run ```kubectl apply```, open the browser<br />
And we get:
```
This site can’t be reached
```
Ingress pod works.<br />
Flask pod works.<br />
But traffic never reaches Flask.<br />

### ❌ Broken Policy Example #1 – Namespace Label Mismatch
### 🧪 Troubleshooting
#### Step 1 – Verify policy

We run :
```bash
kubectl describe networkpolicy allow-ingress-to-flask -n student-app
```
Output:
```
Allowing ingress traffic:
  From:
    NamespaceSelector: name=ingress-nginx
```
#### Step 2 – Check namespace labels
We run :
```bash
kubectl get ns ingress-nginx --show-labels
```
Output:
```
ingress-nginx   kubernetes.io/metadata.name=ingress-nginx
```
**Mismatch discovered :** <br /> 
There is no label `name=ingress-nginx`.<br />
So ingress traffic is denied.<br />
The actual namespace label is `kubernetes.io/metadata.name=ingress-nginx`.<br />

### ✅ Fix
we change the label from
```yaml
namespaceSelector:
  matchLabels:
    name: ingress-nginx
```
to 
```yaml
namespaceSelector:
  matchLabels:
    kubernetes.io/metadata.name: ingress-nginx
```
And apply the new network policy.<br />
**Traffic should be restored.**<br />

### 🔥 Most Important Real-World Lesson

The #1 NetworkPolicy bug in production:<br />
**Label mismatch between podSelector and actual pod labels.**<br /><br />
Always verify:
```bash
kubectl get pods --show-labels -n student-app
```
**Never assume labels.**

## Pod-to-Pod Communication 
let's say we have the following situation :
Frontend pod is running.
Backend pod is running.
Service exists.
DNS works.
But Flask cannot connect to MySQL.
with [NetworkPolicy](./broken/k8s/broken-pods.yaml).


### 🧩 Scenario: Port Restriction Blocks Backend Architecture
### 🧪 Step-by-Step Troubleshooting
#### Step 1 – Verify Pods Are Running
run
```
kubectl get pods -n student-app
```
Output:
```
NAME                            READY   STATUS    RESTARTS   AGE
flask-app-847b7dbd9d-rjzlc       1/1     Running   0          2h
spells-db-7b49b848bb-mbj9q       1/1     Running   0          2h
```
Pods healthy ✅

#### Step 2 – Check Service
run
```
kubectl get svc -n student-app
```
Output:
```
NAME              TYPE        CLUSTER-IP     PORT(S)          AGE
spells-service    NodePort    10.96.142.21   3306:30007/TCP   2h
```
Service exposes 3306 ✅

#### Step 3 – Check Endpoints
run
```
kubectl get endpoints spells-service -n student-app
```
Output:
```
NAME              ENDPOINTS           AGE
spells-service    10.244.0.12:3306    2h
```
Endpoints exist ✅ <br />
Service selector is correct.

#### Step 4 – Test From Inside Flask Pod
```
kubectl exec -it flask-app-847b7dbd9d-rjzlc -n student-app -- sh
```
Inside pod:
```
nc -zv spells-service 3306
```
Output:
```
nc: connect to spells-service (10.96.142.21) port 3306 (tcp) timed out
```
**⚠️ Timeout (not connection refused)** <br />

Timeout strongly suggests NetworkPolicy drop, not application error.

#### Step 5 – Confirm Port Is Actually Open on Backend

From inside cluster (another debug pod):
```
kubectl exec -it spells-db-7b49b848bb-mbj9q -n student-app -- netstat -tuln
```
Output:
```
tcp        0      0 0.0.0.0:3306     0.0.0.0:*     LISTEN
```
MySQL is listening on 3306 ✅

#### Step 6 – Describe NetworkPolicy
```
kubectl describe networkpolicy allow-frontend-to-backend -n student-app
```
Output:
```
Name:         allow-frontend-to-backend
Namespace:    student-app
PodSelector:  app=spells-db

Allowing ingress traffic:
  To Port: 3307/TCP
  From:
    PodSelector: app=flask

Policy Types: Ingress
```
**🚨 There it is.** <br />

Policy allows:
```
To Port: 3307/TCP
```
But service and MySQL use ```3306``` --> Traffic to 3306 is denied.

### 🧠 Why This Happens?
Once a pod is selected by a NetworkPolicy:
```
👉 Only explicitly allowed traffic is permitted.
```
Everything else is denied.<br />
Because this policy restricts ingress to port 3307,<br />
all traffic to 3306 is dropped.<br />
* flask pod → connects to spells-db
* MySQL listens on 3306
* NetworkPolicy accidentally allows only port 3307

### ✅ Fix
we change the port from
```yaml
    ports:
    - protocol: TCP
      port: 3307
```
to 
```yaml
    ports:
    - protocol: TCP
      port: 3306
```
And apply the new network policy.<br />
Check inside Flask pod:
```
nc -zv spells-service 3306
```
Output:
```
Connection to spells-service 3306 port [tcp/mysql] succeeded!
```
Flask logs:
```
Connected to MySQL successfully
```
**Issue resolved.**<br />

## Egress Block
let's say we have the following situation :
Flask cannot:
* Reach MySQL
* Reach external APIs
* Perform DNS lookups

Flask logs:

```
mysql.connector.errors.InterfaceError: 2003: Can't connect to MySQL server
```
Even though MySQL is allowed via ingress policy. <br />
with [NetworkPolicy](./broken/k8s/broken-pods.yaml).
### ❌ Broken Egress Policy Example
### 🧪 Troubleshooting

#### Step 1 – Describe policy

```bash
kubectl describe networkpolicy restrict-flask-egress -n student-app
```

Output:

```
Policy Types: Egress
Egress: <none>
```

🚨 That means deny all egress.

#### Step 2 – Test DNS inside pod
```bash
kubectl exec -it flask-app-xyz -n student-app -- nslookup kubernetes.default
```
Output:
```
connection timed out
```
DNS blocked → confirms egress issue.

### Why This Breaks

If you define policyTypes: Egress<br />
and provide **no egress rules**,<br />
```
👉 Kubernetes denies ALL outgoing traffic.
```
### ✅ Fix – Allow MySQL + DNS
add to your [network policy](./fixed/k8s/egress-block-fix.yaml)
```yaml
  egress:
  - to:
    - podSelector:
        matchLabels:
          app: spells-db
    ports:
    - protocol: TCP
      port: 3306
  - to:
    - namespaceSelector:
        matchLabels:
          kubernetes.io/metadata.name: kube-system
    ports:
    - protocol: UDP
      port: 53
```
Now:
* MySQL works
* DNS works
* Internet still blocked

## Bonus - Service Issue

If service selector is wrong:
```yaml
spec:
  selector:
    app: mysql   # ❌ but pod label is app=spells-db
```
Check:
```bash
kubectl get pods --show-labels -n student-app
kubectl describe service spells-service -n student-app
```
If endpoints are empty:
```bash
kubectl get endpoints spells-service -n student-app
```
Output:
```
<none>
```
That’s not a NetworkPolicy problem — it’s a Service selector bug.
