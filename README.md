# **🔥❌☸️🐳 Kubernetes Chaos Lab 🐳☸️❌🔥**
<br />
<img src="./docs/one-does-not.jpg" alt="meme" style="width:380px;height:260px;"/>
<br /><br />

# **🎯 Purpose 🎯**
This repository provides a hands-on, educational guide to common Kubernetes issues.<br />  
It includes detailed explanations, reproducible examples, and complete configurations. <br />
This guide would help understand, reproduce, and resolve each kubernetes problem effectively.<br />

# **❗🫣 Chaos Scenarios 🫣❗**
1) **[ImagePullBackOff](#️-01---imagepullbackoff-️)**
2) **[CrashLoopBackOff](#️-02---crashloopbackoff-️)**
3) **[Network Issues](#️-03---network-issues-️)**
4) **[Pod Not Schedulable](#️-04---pod-not-schedulable-️)**

---
## **⚙️ 01 - ImagePullBackOff ⚙️**
ImagePullBackOff means that a container could not start because Kubernetes could not pull a container image. <br />
BackOff part indicates that Kubernetes will keep trying to pull the image, with an increasing back-off delay.  <br />

📜 **[Full example : Cases, Identification and Resolution](./01-imagePullBackOff/README.md)**
---
## **⚙️ 02 - CrashLoopBackOff ⚙️**
CrashLoopBackOff means that the pod is stuck in a restart loop. <br />

**Crash** means that Kubernetes was able to successfully pull the image and start your container,
but then the container process keeps failing and crashing (container exited with an error). <br />

After a crash, unless defined otherwise in the pod restart policy (default is ``` restartPolicy: Always ```), Kubernetes automatically restarts it, the container crashes again for the same reason - we enter a crash **restart loop**. <br />

Kubernetes increases the **backoff** (waits longer) before each restart attempt - and that's what we call a **CrashLoopBackoff**. <br />

This indicates that something is wrong with the application or the configuration. <br />

📜 **[Full example : Cases, Identification and Resolution](./02-crashLoopBackOff/README.md)**
---
## **⚙️ 03 - Network Issues ⚙️**
Kubernetes defaults to allowing all traffic to flow into and out of a pod – which could lead to performance issues.<br />
In most actual systems, we would want to control networking, for that we would use **Network Policies**.<br />
When facing a network issue, we would debug the network policies.<br />

📜 **[Full example : Cases, Identification and Resolution](./03-networkPolicy/README.md)**
---
## **⚙️ 04 - Pod Not Schedulable ⚙️**
In Kubernetes, **the scheduler** is responsible for assigning pods to nodes in the cluster based on various criteria.<br />
A Pod in **Pending state** means Kubernetes accepted the Pod object, but the scheduler could not find a suitable node to run it on yet. <br />
The **'Pod Not Scheduled'** error occurs when Kubernetes is unable to find a suitable node to deploy a Pod.<br /> 
This can happen for a variety of reasons, such as resource constraints, node selector mismatches, or incorrect Pod specifications.<br />

📜 **[Full example : Cases, Identification and Resolution](./04-not-schedulable/README.md)**
---