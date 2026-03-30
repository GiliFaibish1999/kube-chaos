## **01 - ImagePullBackOff**
ImagePullBackOff means that a container could not start because Kubernetes could not pull a container image. <br />
BackOff part indicates that Kubernetes will keep trying to pull the image, with an increasing back-off delay.
### **What's happening? 🤷🏻‍♀️​**
<img src="../docs/imagepullbackoff.png" alt="imagepullbackoff" style="width:300px;height:350px;"/>
 
## Investigation Descision Tree
```mermaid
flowchart TD
    A[Pod in ErrImagePull / ImagePullBackOff]:::start --> B[kubectl describe pod]:::action
    B --> C[Look at Events]:::action

    C --> D{What is the pull error?}

    D -->|Not Found| E[Image name or tag is wrong]:::error
    D -->|Repository does not exist| F[Non-existent image]:::error
    D -->|Access denied / unauthorized| G[Private image, missing credentials]:::error
    D -->|TLS / registry unreachable| H[Registry connectivity / certificate issue]:::error
    D -->|Rate limit / unknown| I[Check registry availability and limits]:::error

    E --> E1[Fix image name / tag typo]:::fix
    F --> F1[Use existing image and valid tag]:::fix
    G --> G1[Create imagePullSecret and reference it in deployment]:::fix
    H --> H1[Fix registry URL / certs / network access]:::fix
    I --> I1[Retry later or authenticate to registry]:::fix

    classDef start fill:#1e293b,color:#fff,stroke:#3b82f6;
    classDef action fill:#334155,color:#fff;
    classDef error fill:#7f1d1d,color:#fff;
    classDef fix fill:#064e3b,color:#fff;
```
### **🛄​ Cases 🛄​**
### **A - ImagePullBackOff - invalid image**
My deployment has a typo, thus, it says "nginy" instead of "nginx". <br />
"nginy" does exist in the docker hub, but it is a repo and not an image, so, pulling it would fail.
### **B - ImagePullBackOff - non existent image**
My deployment has a typo, thus, it says "nginyyy" instead of "nginx". <br />
"nginyyy" does not exist in the docker hub, so, pulling it would fail.
### **C - ImagePullBackOff - permission denied**
My deployment is calling an image defined as "private" in my registry without sufficient credentials in the ``` imagePullSecret ```. <br />
Kubelet would not be able to access the image, so, pulling it would fail.
### **Identification**
kubernetes would throw ``` ErrImagePull ``` , then it would try again in 10s, then in 20s, then in 40's...this incremental process of delay is called "BackOff". <br />
for example : 
it would start as 
```
$ kubectl get pods -w
NAME                                    READY   STATUS             RESTARTS          AGE
nginx-app-123f45b67-sb7ch               0/1     ErrImagePull       0                 13s 
```
and eventually ``` ErrImagePull ``` would turn into ``` ImagePullBackOff ```
```
$ kubectl get pods -w
NAME                                    READY   STATUS             RESTARTS          AGE
nginx-app-123f45b67-sb7ch               0/1     ImagePullBackOff   0                 25s 
```
### **troubleshooting A&B**
fix the typo to call a valid image
### **troubleshooting C**
First, run the ``` kubectl create secret ``` command for secret creation <br /> 
**Create a Secret with Docker credentials:**
```
kubectl create secret docker-registry demo --docker-server=<your-registry-server> --docker-username=<your-name> --docker-password=<your-pword> --docker-email=<your-email>
```
**Create a Secret with AWS ECR credentials:**
```
kubectl create secret docker-registry  \
  --docker-server=${AWS_ACCOUNT}.dkr.ecr.${AWS_REGION}.amazonaws.com \
  --docker-username=AWS \
  --docker-password=$(aws ecr get-login-password) \
  --namespace=default
```
After executing this command, check the secret was added, on the docker credentials option for example, you should see something like this : 
```
$ kubectl get secrets
NAME    TYPE                            DATA    AGE
demo    kubernetes.io/dockerconfigjson  1       13s 
```
now, add to the deployment yaml file a reference to that secret 
``` 
imagePullSecrets: 
- name: demo
```
and update the name of the image with your username as a starter
```yaml 
- name: nginx
  image: gilifaibish/gili-rep-nginx:1.1.1
``` 
After that, apply again
``` 
kubectl apply -f k8s/private-deployment.yaml
``` 
then, check on the pods
``` 
$ kubectl get pods -w
NAME                                    READY   STATUS              RESTARTS          AGE
nginx-app-123f45b67-sb7ch               0/1     ImagePullBackOff    0                 9m33s 
nginx-app-123f45b67-sb7ch               0/1     Terminating         0                 6m25s 
nginx-app-123f45b67-tg9k8               0/1     Pending             0                 0s 
nginx-app-123f45b67-tg9k8               0/1     ContainerCreating   0                 0s 
nginx-app-123f45b67-tg9k8               1/1     Running             0                 7s 
``` 
