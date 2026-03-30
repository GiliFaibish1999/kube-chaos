## **04 - Pod Not Schedulable**
In Kubernetes, the scheduler is responsible for assigning pods to nodes in the cluster based on various criteria.<br />
Sometimes, you might encounter situations where pods are not being scheduled as expected. <br />
A Pod in Pending state means Kubernetes accepted the Pod object, but the scheduler could not find a suitable node to run it on yet. <br />
In other words, the Pod exists, but it has not been assigned to a node.<br />
This can happen because of resource shortages, taints, node selection rules, or other scheduling constraints. <br />
The 'Pod Not Scheduled' error occurs when Kubernetes is unable to find a suitable node to deploy a Pod.<br /> 

### **What's happening? 🤷🏻‍♀️​**
When a Pod stays in Pending with PodScheduled=False, it means the scheduler examined the available nodes and rejected all of them. The reason is usually visible in the Pod events section, where Kubernetes explains why each candidate node was not suitable. In your case, the scheduler reported that one node had an untolerated taint and the other nodes did not satisfy the topology spread rule.
<img src="../docs/scheduler.png" alt="scheduler" style="width:450px;height:300px;"/>

### My Overall environment
Let's say I created a cluster with 1 control plane and 2 worker nodes using my [cluster configuration file](./cluster/kind-cluster.yaml) and my [cluster creation script](./cluster-creation.sh).<br />
now I can get the nodes and see the following :
```bash
❯ kind get clusters                                  37s Py kube
gili
❯ kubectl get nodes                                  37s Py kube ○ kind-gili
NAME                 STATUS   ROLES           AGE   VERSION
gili-control-plane   Ready    control-plane   51m   v1.35.0
gili-worker          Ready    <none>          50m   v1.35.0
gili-worker2         Ready    <none>          50m   v1.35.0
```

### **🔎 General Identification 🔍**
1) Get the name of the problematic pod
```
❯ kubectl get pods -n my_namespace
NAME                             READY   STATUS    RESTARTS   AGE
html-frontend-8468b757f5-hkj7r   0/1     Pending   0          38s
```
2) Describe the pod
```
❯ kubectl describe pod html-frontend-8468b757f5-hkj7r -n my_namespace
```
**Look at these two parts carefully:**
* ```PodScheduled```
* ```Events```
Example:
```
Conditions:
  Type           Status
  PodScheduled   False 
```
and 
```
Events:
  Type     Reason            Age    From               Message
  ----     ------            ----   ----               -------
  Warning  FailedScheduling  2m12s  default-scheduler  0/3 nodes are available: 1 node(s) had untolerated taint(s), 2 node(s) didn't match pod topology spread constraints. no new claims to deallocate, preemption: 0/3 nodes are available: 1 Preemption is not helpful for scheduling, 2 No preemption victims found for incoming pod.
```
4) Now classify the reason:
* Node Selector Issue
* Node Affinity Issue
* Taints and Toleration Issue
* Topology Apread Issue
* Insufficient Resources
* PVC / Storage Issue

## Investigation Descision Tree
```mermaid
flowchart TD
    A[Pod is Pending]:::start --> B[kubectl describe pod]:::action

    B --> C{Insufficient cpu/memory?}
    C -->|Yes| C1[Resource Issue]:::error
    C -->|No| D{Node selector mismatch?}

    D -->|Yes| D1[Node Selector Issue]:::error
    D -->|No| E{Node affinity mismatch?}

    E -->|Yes| E1[Node Affinity Issue]:::error
    E -->|No| F{Untolerated taint?}

    F -->|Yes| F1[Taints / Tolerations Issue]:::error
    F -->|No| G{Topology spread constraints?}

    G -->|Yes| G1[Topology Issue]:::error
    G -->|No| H[Check PVC / Storage / Node Readiness]:::info

    classDef start fill:#1e293b,color:#fff,stroke:#3b82f6;
    classDef action fill:#334155,color:#fff;
    classDef error fill:#7f1d1d,color:#fff;
    classDef info fill:#064e3b,color:#fff;
```
## Full Guide Examples 

1) [Node Selector](#node-selector)
2) [Node Affinity](#node-affinity)
3) [Taints & Tolerations](#taints--tolerations)
4) [Topology Constraints](#topology-constraints)
5) [Insufficient Resources](#insufficient-resources)

### **🛄​ Cases 🛄​**
---
### Node Selector
### what is it?
Node Selector is a simple way to constrain pods to nodes with specific labels. It allows you to specify a set of key-value pairs that must match the node's labels for a pod to be scheduled on that node. Usage: Include a nodeSelector field in the pod's YAML definition to specify the required labels
### Example
Let's say we applied the following [deployment](./broken/node-selector.yaml). <br />
and we get 
```
 ❯ kubectl get pods -n java-html-project               Py kube ○ kind-gili
NAME                                READY   STATUS    RESTARTS   AGE
nginx-deployment-3569b777f5-hbj3r   0/1     Pending   0          38s
```
we will describe the pod and see
```
❯ kubectl describe pod nginx-deployment-3569b777f5-hbj3r -n java-html-project
.
.
.
QoS Class:
Node-Selectors: node-name=blabla-node
Tolerations: node.kubernetes.io/not-ready: No Execute op=Exists for 300s
             node.kubernetes.io/unreachable: No Execute op=Exists for 300s
Events:
  Type     Reason            Age    From               Message
  ----     ------            ----   ----               -------
Warning Failed Scheduling 54s default-scheduler 0/3 nodes are available: 1 node(s) had untolerated taint {node-role.kubernetes.io/control-plane: }, 3 node(s) didn't match Pod's node affinity/selector. preemption: 0/3 nodes are available: 3 Preemption is not helpful for scheduling.
```
we can notice the line ```3 node(s) didn't match Pod's node affinity/selector.```
now, we can see we have 3 nodes, but none are available for selection.
```bash
❯ kubectl get nodes                                  37s Py kube ○ kind-gili
NAME                 STATUS   ROLES           AGE   VERSION
gili-control-plane   Ready    control-plane   51m   v1.35.0
gili-worker          Ready    <none>          50m   v1.35.0
gili-worker2         Ready    <none>          50m   v1.35.0
```
why?
let's look into the pod
```
❯ kubectl edit pod nginx-deployment-3569b777f5-hbj3r -n java-html-project
.
.
.
spec:
    containers:
    -image: nginx:1.14.2
        imagePullPolicy: IfNotPresent name: nginx
        ports:
        - containerPort: 80
        protocol: TCP
        resources: {}
        terminationMessagePath: /dev/termination-log terminationMessagePolicy: File
        volumeMounts:
        - mountPath: /var/run/secrets/kubernetes.io/serviceaccount name: kube-api-access-pxvx8
        readOnly: true 
dnsPolicy: ClusterFirst
enableServiceLinks: true
nodeSelector:
    node-name: blabla-worker
preemption Policy: Preempt LowerPriority
priority: 0
restartPolicy: Always
schedulerName: default-scheduler
securityContext: {}
serviceAccount: default
serviceAccountName: default
terminationGracePeriodSeconds: 30
```
we can notice here that this pod is using a node selector with ```node-name: blabla-worker```
this field tells the kube scheduler to schedule the pod only on a particular node (blabla-worker), 
but this node does not exist in my cluster
```bash
❯ kubectl get nodes                                  37s Py kube ○ kind-gili
NAME                 STATUS   ROLES           AGE   VERSION
gili-control-plane   Ready    control-plane   51m   v1.35.0
gili-worker          Ready    <none>          50m   v1.35.0
gili-worker2         Ready    <none>          50m   v1.35.0
```
### ✅ fix 
either edit the selector to an existing deployment and remove the node selector (this part)
```yaml
    spec:
      nodeSelector:
        node-name: blabla-node
```
or edit and label a node as ```node-name: blabla-node```
```
❯ kubectl edit node gili-worker2
```
go to label section and add 
```
labels:
    node-name: blabla-node
```
---
### Node Affinity
### what is it?
Node Affinity is a more expressive way to specify rules about the placement of pods relative to nodes' labels. It allows you to specify rules that apply only if certain conditions are met. Usage: Define nodeAffinity rules in the pod's YAML definition, specifying required and preferred node selectors.
### Example
Let's say we applied the following [deployment](./broken/affinity.yaml)<br />
Now we run:
```
❯ kubectl get pods -n java-html-project
```
and we see:
```
NAME                  READY   STATUS    RESTARTS   AGE
nginx-affinity-xxxx   0/1     Pending   0          30s
```
Describe:
```
kubectl describe pod nginx-affinity-xxxx -n java-html-project
```
and in the response, we see
```
Warning  FailedScheduling  default-scheduler  
0/3 nodes are available: 3 node(s) didn't match Pod's node affinity/selector.
```
#### Root Cause
The pod requires nodes with:
```
disktype: ssd
```
But none of the nodes have that label.
### ✅ fix
#### Option 1 — remove the affinity rule:

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  name: nginx-affinity
  namespace: java-html-project
spec:
  replicas: 1
  selector:
    matchLabels:
      app: nginx-affinity
  template:
    metadata:
      labels:
        app: nginx-affinity
    spec:
      containers:
        - name: nginx
          image: nginx
```
#### Option 2 — label a node:
```
kubectl label node gili-worker disktype=ssd
```
#### Option 3 — soften the affinity rule using preferred
unlike Node Selector, with Affinity we have the option to be more flexible with the scheduler.
we can use the ```preferredDuringSchedulingIgnoredDuringExecution``` option to prefer nodes that satisfy our requirement, but if none are available - use ones that don't.
In here, we would replace this :
```yaml
      affinity:
        nodeAffinity:
          requiredDuringSchedulingIgnoredDuringExecution:
            nodeSelectorTerms:
              - matchExpressions:
                  - key: disktype
                    operator: In
                    values:
                      - ssd
```
With this:
```yaml
      affinity:
        nodeAffinity:
          preferredDuringSchedulingIgnoredDuringExecution:
          - weight: 1
            preference:
              matchExpressions:
                  - key: disktype
                    operator: In
                    values:
                      - ssd
```

---
### Taints & Tolerations
### what is it?
**Taints** <br /> 
are applied to nodes to repel certain pods. They allow nodes to refuse pods unless the pods have a matching toleration.<br /> 
Usage: Use kubectl taint command to apply taints to nodes. Include tolerations field in the pod's YAML definition to tolerate specific taints.<br /> <br /> 
**Tolerations**<br /> 
Tolerations are applied to pods and allow them to schedule onto nodes with matching taints. <br /> 
They override the effect of taints.<br /> 
Usage: Include tolerations field in the pod's YAML definition to specify which taints the pod tolerates.
<br /> <br /> 

#### General idea :
* Taints are applied to nodes to repel pods.
* A node with a taint will not accept pods unless they tolerate it.

### Example
Let's say we applied the following taint :
```
 ❯ kubectl taint nodes gili-worker special=true:NoSchedule
```
And we try to apply this [deployment](./broken/taint.yaml).
and we get 
```
 ❯ kubectl get pods -n java-html-project 
NAME                                READY   STATUS    RESTARTS   AGE
nginx-taint-12345678-gij7r          0/1     Pending   0          38s
```
we will describe the pod and see
```
0/3 nodes are available: 1 node(s) had untolerated taint(s)
```
#### Root Cause
Node has taint:
```
special=true:NoSchedule
```
**Pod does not tolerate it → scheduler rejects node.**

### ✅ fix
Add a toleration to tolerate the taint.
Add to the [deployment](./fixed/taint-toleration.yaml) :
```yaml
      tolerations:
        - key: "special"
          operator: "Equal"
          value: "true"
          effect: "NoSchedule"
```
---
### Topology Constraints
### what is it?
Topology Spread Constraints control how pods are distributed across nodes.
### Example
Let's say we applied the following [deployment](./broken/frontend-deployment.yaml). <br />
we updated the app code, ran
```
docker build --no-cache -t java-html-frontend:latest frontend/
kind load docker-image java-html-frontend:latest --name gili
kubectl rollout restart deployment/html-frontend -n java-html-project
```
and we get 
```
 ❯ kubectl get pods -n java-html-project 
NAME                                READY   STATUS    RESTARTS   AGE
html-frontend-8468b757f5-hkj7r      0/1     Pending   0          38s
```
we will describe the pod and see
```
❯ kubectl describe pod html-frontend-8468b757f5-hkj7r -n java-html-project
.
.
.
QoS Class:                    Burstable
Node-Selectors:               <none>
Tolerations:                  node.kubernetes.io/not-ready:NoExecute op=Exists for 300s
                              node.kubernetes.io/unreachable:NoExecute op=Exists for 300s
Topology Spread Constraints:  kubernetes.io/hostname:DoNotSchedule when max skew 1 is exceeded for selector app=html-frontend
Events:
  Type     Reason            Age    From               Message
  ----     ------            ----   ----               -------
  Warning  FailedScheduling  2m12s  default-scheduler  0/3 nodes are available: 1 node(s) had untolerated taint(s), 2 node(s) didn't match pod topology spread constraints. no new claims to deallocate, preemption: 0/3 nodes are available: 1 Preemption is not helpful for scheduling, 2 No preemption victims found for incoming pod.
```
we can notice the line ```2 node(s) didn't match pod topology spread constraints.```

let's look at our topology constraints
```yaml
      topologySpreadConstraints:
        - maxSkew: 1
          topologyKey: kubernetes.io/hostname
          whenUnsatisfiable: DoNotSchedule
          labelSelector:
            matchLabels:
              app: html-frontend
```
**That means:**<br />
* Kubernetes sees **3 nodes total**
* the control-plane is **tainted**, so your app cannot run there
* but the topology spread logic is still trying to keep the pods evenly spread across the node domains
* with the control-plane effectively unavailable, the third pod cannot be placed without   violating the strict ```DoNotSchedule``` rule
Also, because this happened during a rolling restart, Kubernetes temporarily created a new pod before deleting an old one. So for a moment it wants 3 frontend pods, not 2<br /><br />

**Why this happens during restart**<br />

A Deployment rolling update usually does this:
* create a new pod first
* then remove an old pod
With ```replicas: 2```, that often means a temporary total of 3 pods.<br />
But your hard topology rule says: do not schedule if the spread would be violated.<br />
So the third pod stays Pending until one old pod goes away.<br />

### ✅ fix
we can fix this by changing topology spread to soft behavior.
Change:
```yaml
whenUnsatisfiable: DoNotSchedule
```
to:
```yaml
whenUnsatisfiable: ScheduleAnyway
```
That keeps the preference to spread, but does not block rollout.
delete the deployment, and reapply :
```
❯ kubectl delete deployment/html-frontend -n java-html-project
deployment.apps "html-frontend" deleted
❯ kubectl apply -f k8s/frontend-deployment.yaml               Py kube ○ kind-gili
deployment.apps/html-frontend created
```
problem is fixed :
```
❯ kubectl get pods -n java-html-project                       34s Py kube ○ kind-gili
NAME                            READY   STATUS    RESTARTS   AGE
html-frontend-96b7b45c6-n9drc   1/1     Running   0          36s
html-frontend-96b7b45c6-x5hz8   1/1     Running   0          43s
java-backend-588f555d89-6s6s9   1/1     Running   0          41m
java-backend-588f555d89-8lpkp   1/1     Running   0          41m
```
---
### Insufficient Resources
### what is it?
Kubernetes schedules pods based on **available node resources** (CPU & memory).<br />
Each pod defines requests (minimum required) and limits (maximum allowed).<br /><br />
If no node has enough **free resources to satisfy the pod’s requests**,<br />
the pod will remain in **Pending** state.
### Example
Let's say we applied a [deployment](./broken/heavy.yaml) with a pod that requires the following resources :
```yaml
  resources:
    requests:
      cpu: "4000m"
      memory: "8Gi"
    limits:
      cpu: "4000m"
      memory: "8Gi"
```
Now we run:
```
❯ kubectl get pods -n java-html-project
```
and we see:
```
NAME             READY   STATUS    RESTARTS   AGE
heavy-app-xxxx   0/1     Pending   0          20s
```
we describe the pod:
```
❯ kubectl describe pod heavy-app-xxxx -n java-html-project
```
and we see in the response:
```
Warning  FailedScheduling  default-scheduler  
0/3 nodes are available: 3 Insufficient cpu, 3 Insufficient memory
```
let's get the nodes :
```
❯ kubectl get nodes                                           Py kube ○ kind-gili
NAME                 STATUS   ROLES           AGE   VERSION
gili-control-plane   Ready    control-plane   19h   v1.35.0
gili-worker          Ready    <none>          19h   v1.35.0
gili-worker2         Ready    <none>          19h   v1.35.0
```
and describe the worker nodes <br />
first worker
```
❯ kubectl describe node gili-worker 
```
Node resource limits according to the response
```
Allocated resources:
  (Total limits may be over 100 percent, i.e., overcommitted.)
  Resource           Requests    Limits
  --------           --------    ------
  cpu                300m (3%)   1100m (13%)
  memory             306Mi (3%)  562Mi (7%)
  ephemeral-storage  0 (0%)      0 (0%)
  hugepages-1Gi      0 (0%)      0 (0%)
  hugepages-2Mi      0 (0%)      0 (0%)
  hugepages-32Mi     0 (0%)      0 (0%)
  hugepages-64Ki     0 (0%)      0 (0%)
```
second worker
```
❯ kubectl describe node gili-worker2
```
Node resource limits according to the response
```
Allocated resources:
  (Total limits may be over 100 percent, i.e., overcommitted.)
  Resource           Requests    Limits
  --------           --------    ------
  cpu                300m (3%)   1100m (13%)
  memory             306Mi (3%)  562Mi (7%)
  ephemeral-storage  0 (0%)      0 (0%)
  hugepages-1Gi      0 (0%)      0 (0%)
  hugepages-2Mi      0 (0%)      0 (0%)
  hugepages-32Mi     0 (0%)      0 (0%)
  hugepages-64Ki     0 (0%)      0 (0%)
```
#### Root Cause
The pod requests:
```yaml
cpu: "4000m"
memory: "8Gi"
```
But both worker nodes have limits:
* 1100m CPU
* 562Mi Memory

So, <br />
**no node can satisfy the request → scheduler rejects all nodes.**

### ✅ fix

#### Solution - Reduce Resource requests and use Autoscaling
Scalability is one of the core value propositions of Kubernetes (K8s).<br />
Thus, we don't have to request such large loads, we can reduce resource allocation and use autoscaling to adjust in case more resources are needed.<br />

The different types of autoscaling in Kubernetes :
1) **Cluster Autoscaler (CA):** adjusts the number of nodes in the cluster when pods fail to schedule or when nodes are underutilized.
2) **Horizontal Pod Autoscaler (HPA):** adjusts the number of replicas of an application.
3) **Vertical Pod Autoscaler (VPA):** adjusts the resource requests and limits of a container.

A simple way to think about the Kubernetes autoscaling functionality is that **HPA and VPA** operate at the **pod level**, 
whereas **CA** works at the **cluster level**.

#### Solution Example with VPA
Solution - reduce resource requests & add a VPA. <br />
reduce the limits
```yaml
    resources:
      requests:
        cpu: "100m"
        memory: "128Mi"
      limits:
        cpu: "500m"
        memory: "256Mi"
```
and add a VPA to be able to autoscale in case more resources are required
```yaml
apiVersion: autoscaling.k8s.io/v1
kind: VerticalPodAutoscaler
metadata:
  name: heavy-app-vpa
  spec:
    targetRef:
      apiVersion: "apps/v1"
      kind: Deployment
      name: heavy-app
    updatePolicy:
      updateMode: "Recreate"  
```
#### *Note - VPA Definition:*

In Kubernetes, a VerticalPodAutoscaler automatically updates a workload management resource.<br />
VPA watches pods over time, observes how much CPU and memory they actually use, <br />
and recommends or applies updated resource requests and limits. <br />
It helps developers who are unsure of the right numbers and ensures pods don’t crash due to insufficient memory or hog resources unnecessarily. <br /><br />

---
