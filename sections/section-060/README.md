---
draft: true
exam_objectives:
- Managing Traffic with the Gateway API (Gateway, HTTPRoutes)
---
# Managing Traffic with the Gateway API (Gateway, HTTPRoutes)

This section explains how the Gateway API describes traffic that enters a cluster. It covers the roles of the GatewayClass, the Gateway and the route objects, how a route attaches to a listener, and how an HTTPRoute matches, changes and splits requests before it sends them to Services.

Each module has a landing page, two reading parts and a summary. The readings use a private playground for hands-on steps. Each module has one graded lab, and the section ends with a capstone lab and a knowledge check.

## Modules

**The Gateway API Resource Model**

- Explain why the Gateway API has separate resources for the infrastructure owner and the application owner.
- Describe the GatewayClass, the Gateway and its listeners, and how a controller claims a class.
- Explain how a route attaches to a listener and what `allowedRoutes` restricts.
- Explain why a route in another namespace needs a ReferenceGrant to reach a Service.

**Routing With HTTPRoute**

- Write an HTTPRoute with hostnames, matches, filters and backends.
- Predict which rule wins when several matches fit one request.
- Use filters to redirect, rewrite and change headers, and use weights to split traffic.
- Read the status conditions of a route to find why traffic does not arrive.

## Labs and quiz

The labs are marked UNTESTED: they passed static checks and have not been run. The capstone lab combines the skills of the section. The quiz has single-choice questions and a pass score of 70 percent.
