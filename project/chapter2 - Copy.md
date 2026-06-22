# CHAPTER TWO: THEORETICAL FRAMEWORK AND VIM

## Introduction

This chapter develops the theoretical framework that underpins the analysis and numerical treatment of Volterra integral equations, and then presents the Variational Iteration Method (VIM) as the principal semi-analytical scheme adopted in this thesis. The chapter is written to provide a coherent mathematical route from foundational integral-equation theory to a practical iterative algorithm that can be implemented for linear and nonlinear models. Emphasis is placed on the properties of kernel functions, the distinction between first-kind and second-kind Volterra equations, and the principal existence, uniqueness, and convergence mechanisms that justify iterative solution strategies in applied settings (Kress, 1989; Linz, 1985; Wazwaz, 2011).

Volterra integral equations arise naturally in systems with memory, hereditary effects, and cumulative state dependence. Their upper limit of integration coincides with the independent variable, reflecting causality in many physical, engineering, and biological models. Because of this causal structure, Volterra operators differ in essential ways from Fredholm operators, and these differences strongly influence solvability, stability, and computational tractability. The second-kind form often admits constructive fixed-point iteration under mild hypotheses, while the first-kind form is frequently ill-posed and requires regularisation or reformulation before stable computation is possible (Kress, 1989; Linz, 1985).

The chapter also introduces selected tools from the calculus of variations, including Euler–Lagrange theory and Lagrange multipliers, because VIM is built upon a correction functional whose stationarity conditions determine an optimal Lagrange multiplier. In this approach, the multiplier is not arbitrary; it is computed from variational constraints so that each iteration corrects the preceding approximation in a mathematically structured manner. The resulting scheme has proven effective for broad classes of linear and nonlinear integral and integro-differential equations (He, 2007; Wazwaz, 2011).

## Volterra Integral Equations: Basic Concepts

**Definition (Volterra equation of the second kind).** A Volterra integral equation of the second kind on $[0,a]$ is

$$
y(x)=f(x)+\int_{0}^{x}K(x,t)\,y(t)\,\mathrm{d}t,\qquad 0\le x\le a,
$$

where $f$ and $K$ are given, and $y$ is the unknown function.

**Definition (Volterra equation of the first kind).** A Volterra integral equation of the first kind on $[0,a]$ is

$$
\int_{0}^{x}K(x,t)\,y(t)\,\mathrm{d}t=g(x),\qquad 0\le x\le a,
$$

where $g$ and $K$ are prescribed and $y$ is unknown.

The second-kind equation can be written operatorially as

$$
(I-\mathcal{K})y=f,\qquad (\mathcal{K}y)(x):=\int_{0}^{x}K(x,t)y(t)\,\mathrm{d}t.
$$

This form clarifies why fixed-point procedures are natural: one seeks $y$ satisfying $y=\mathcal{T}(y)$ with $\mathcal{T}(y):=f+\mathcal{K}y$. In contrast, the first-kind equation does not isolate $y$ outside the integral and is often sensitive to perturbations in data.

**Remark.** If the kernel is sufficiently smooth and non-degenerate along the diagonal $x=t$, a first-kind Volterra equation can sometimes be differentiated to obtain a second-kind equation. This procedure may recover well-posedness, but only under regularity and compatibility conditions on the data.

## Kernel Functions and Their Classification

The kernel $K(x,t)$ encodes the weighting of historical states and largely determines analytical behaviour. Three categories are especially relevant for both theory and numerical design.

### Symmetric Kernels

**Definition (Symmetric kernel).** A kernel $K$ is symmetric on a domain $\Omega\subset\mathbb{R}^{2}$ if

$$
K(x,t)=K(t,x),\qquad (x,t)\in\Omega.
$$

Symmetry is more commonly emphasised in Fredholm problems on rectangular domains; however, it remains conceptually useful in Volterra analysis when kernels are considered as restrictions of broader bivariate functions. Symmetry often yields favourable spectral properties for associated operators, and in weak formulations can simplify bilinear forms by reducing asymmetry in integral terms (Kress, 1989). In practice, Volterra kernels need not be symmetric, because causality imposes triangular domains $0\le t\le x$.

### Degenerate (Separable) Kernels

**Definition (Degenerate kernel).** A kernel is called degenerate (or separable) of rank $m$ if it can be represented as

$$
K(x,t)=\sum_{j=1}^{m}a_{j}(x)b_{j}(t).
$$

Degenerate kernels reduce integral equations to finite-dimensional algebraic systems after substitution. For the second-kind equation,

$$
y(x)=f(x)+\sum_{j=1}^{m}a_j(x)\int_0^x b_j(t)y(t)\,\mathrm{d}t,
$$

one introduces auxiliary unknowns

$$
c_j(x):=\int_0^x b_j(t)y(t)\,\mathrm{d}t,
$$

and obtains a coupled differential or integral-algebraic system for $\{c_j\}_{j=1}^{m}$. This structure is central in reduced-order modelling and has direct implications for low-rank quadrature and efficient iteration.

### Singular Kernels

**Definition (Singular kernel).** A kernel is singular if it is unbounded or non-integrable in the classical sense at some points, frequently near the diagonal $x=t$. A common weakly singular Volterra kernel has the form

$$
K(x,t)=\frac{\kappa(x,t)}{(x-t)^{\alpha}},\qquad 0<\alpha<1.
$$

Singular kernels naturally appear in fractional processes and anomalous transport models. Weak singularity can still permit well-defined integral operators in weighted spaces, but stronger regularity assumptions and specialised numerical treatment are required. In VIM applications, singular kernels affect residual evaluation and may require graded meshes or transformed variables to maintain convergence quality (Linz, 1985; Wazwaz, 2011).

## Existence and Uniqueness Theory

### Banach Fixed-Point Framework

Consider the Banach space $C[0,a]$ with the sup norm $\|y\|_{\infty}=\max_{x\in[0,a]}|y(x)|$. For

$$
y=\mathcal{T}(y):=f+\mathcal{K}y,\qquad (\mathcal{K}y)(x)=\int_0^x K(x,t)y(t)\,\mathrm{d}t,
$$

assume $K$ is continuous on the Volterra triangle

$$
\Delta_a:=\{(x,t):0\le t\le x\le a\},
$$

and define

$$
M:=\max_{(x,t)\in\Delta_a}|K(x,t)|.
$$

Then

$$
|(\mathcal{K}y_1)(x)-(\mathcal{K}y_2)(x)|
\le \int_0^x M|y_1(t)-y_2(t)|\,\mathrm{d}t
\le Ma\|y_1-y_2\|_{\infty}.
$$

Hence

$$
\|\mathcal{T}(y_1)-\mathcal{T}(y_2)\|_{\infty}\le Ma\|y_1-y_2\|_{\infty}.
$$

If $Ma<1$, $\mathcal{T}$ is a contraction and has a unique fixed point.

**Theorem (Local existence and uniqueness for second-kind Volterra equations).** Let $f\in C[0,a]$ and $K\in C(\Delta_a)$. If $Ma<1$, where $M=\max_{\Delta_a}|K|$, then the second-kind Volterra equation has a unique solution in $C[0,a]$.

Even when $Ma\ge1$, Volterra structure often still yields uniqueness globally through continuation on subintervals and Grönwall-type estimates, unlike many Fredholm counterparts (Kress, 1989; Linz, 1985). This practical robustness helps explain the effectiveness of constructive iterative methods.

### Uniqueness by Grönwall Inequality

Suppose $y_1$ and $y_2$ both satisfy the second-kind Volterra equation. Their difference $e=y_1-y_2$ obeys

$$
|e(x)|\le \int_0^x M|e(t)|\,\mathrm{d}t.
$$

By Grönwall's inequality,

$$
|e(x)|\le 0\cdot e^{Mx}=0,\qquad x\in[0,a],
$$

thus $y_1\equiv y_2$. Therefore, uniqueness may hold without requiring $Ma<1$ over the entire interval.

## Iterated Kernels and Resolvent Theory

### Neumann Expansion

Successive substitution in the second-kind equation yields

$$
y=f+\mathcal{K}f+\mathcal{K}^{2}f+\cdots+\mathcal{K}^{n}f+\mathcal{K}^{n+1}y.
$$

The iterated kernels are defined recursively by

$$
K_1(x,t):=K(x,t),
$$

$$
K_{n+1}(x,t):=\int_t^x K(x,s)K_n(s,t)\,\mathrm{d}s,\qquad n\ge1.
$$

Then

$$
(\mathcal{K}^n f)(x)=\int_0^x K_n(x,t)f(t)\,\mathrm{d}t.
$$

For bounded continuous kernels one obtains the estimate

$$
|K_n(x,t)|\le M^n\frac{(x-t)^{n-1}}{(n-1)!},
$$

which implies factorial decay in $n$ and therefore absolute convergence of the corresponding series.

### Resolvent Kernel

**Definition (Resolvent kernel).** The resolvent kernel is

$$
R(x,t):=\sum_{n=1}^{\infty}K_n(x,t),
$$

when the series converges.

The solution can then be written as

$$
y(x)=f(x)+\int_0^x R(x,t)f(t)\,\mathrm{d}t.
$$

This resolvent representation offers both analytical insight and a benchmark for assessing iterative methods. In applications where $R$ can be approximated effectively, one obtains direct high-accuracy solutions; otherwise, iterative schemes like Picard and VIM provide practical alternatives.

## Picard Successive Approximation

**Definition (Picard sequence).** Given an initial guess $y_0$, define

$$
y_{n+1}(x)=f(x)+\int_0^x K(x,t)y_n(t)\,\mathrm{d}t,\qquad n=0,1,2,\ldots
$$

For contraction settings, the Picard iteration converges geometrically:

$$
\|y_n-y\|_{\infty}\le \frac{(Ma)^n}{1-Ma}\|y_1-y_0\|_{\infty}.
$$

For Volterra equations one can often establish convergence under weaker conditions due to the triangular integration domain and the factorial estimates for iterated kernels. Picard iteration is conceptually straightforward and serves as a useful theoretical precursor to VIM, where the correction term is generated variationally rather than by direct substitution.

## Laplace Transform Methods for Volterra Equations

When kernels are of convolution type, $K(x,t)=k(x-t)$, the second-kind equation becomes

$$
y(x)=f(x)+(k*y)(x),\qquad (k*y)(x):=\int_0^x k(x-t)y(t)\,\mathrm{d}t.
$$

Taking Laplace transforms yields

$$
Y(s)=F(s)+K(s)Y(s),
$$

hence

$$
Y(s)=\frac{F(s)}{1-K(s)}.
$$

This expression can produce a closed-form solution when inversion is tractable, and it also supports existence analysis by identifying poles and growth conditions.

For first-kind convolution equations,

$$
(k*y)(x)=g(x),
$$

one has

$$
K(s)Y(s)=G(s),\qquad Y(s)=\frac{G(s)}{K(s)}.
$$

If $K(s)$ decays strongly or vanishes near relevant frequencies, inversion amplifies noise and the problem becomes ill-posed. This sensitivity motivates regularisation before applying iterative correction schemes (Kress, 1989).

## Convergence Considerations for Volterra Iterations

Convergence theory for iterative methods on Volterra equations generally combines one or more of the following principles:

1. boundedness and continuity of the kernel;
2. Lipschitz continuity of nonlinear terms;
3. compactness or complete continuity in suitable spaces;
4. Volterra-triangular structure, yielding factorially small iterated operators;
5. stability of correction functionals under perturbation.

**Theorem (Prototype convergence statement for nonlinear Volterra equations).** Consider

$$
y(x)=f(x)+\int_0^x K(x,t)F(t,y(t))\,\mathrm{d}t,
$$

where $K$ is continuous and $F$ is Lipschitz in $y$ with constant $L$ on a domain containing the iterates. If

$$
\sup_{x\in[0,a]}\int_0^x |K(x,t)|\,\mathrm{d}t\cdot L<1,
$$

then the fixed-point map is contractive and the Picard sequence converges uniquely in $C[0,a]$.

VIM convergence results are frequently obtained by showing that the induced correction operator is equivalent to or dominated by a convergent fixed-point process under similar Lipschitz-type assumptions (He, 2007; Wazwaz, 2011).

## Calculus of Variations Foundations for VIM

### Functionals and Admissible Variations

Let

$$
\mathcal{J}[y]=\int_{x_0}^{x_1}\mathcal{L}(x,y(x),y'(x))\,\mathrm{d}x
$$

be a functional on admissible functions satisfying prescribed boundary conditions. A variation is introduced by

$$
y_{\varepsilon}(x)=y(x)+\varepsilon\eta(x),
$$

where $\eta$ is a smooth test function satisfying the appropriate endpoint constraints.

**Definition (First variation).** The first variation of $\mathcal{J}$ at $y$ in direction $\eta$ is

$$
\delta \mathcal{J}[y;\eta]
:=\left.\frac{\mathrm{d}}{\mathrm{d}\varepsilon}\mathcal{J}[y+\varepsilon\eta]\right|_{\varepsilon=0}.
$$

Stationarity requires $\delta\mathcal{J}=0$ for all admissible $\eta$. Integration by parts then yields the Euler–Lagrange equation.

### Euler–Lagrange Equation

**Theorem (Euler–Lagrange).** If $y$ is a stationary function of the functional $\mathcal{J}$, then

$$
\frac{\partial \mathcal{L}}{\partial y}
-\frac{\mathrm{d}}{\mathrm{d}x}\left(
\frac{\partial \mathcal{L}}{\partial y'}
\right)=0.
$$

This theorem is essential for VIM because the Lagrange multiplier in the correction functional is obtained from stationarity conditions analogous to the Euler–Lagrange equation. The correction structure is therefore not heuristic alone; it is constrained by variational optimality principles (Gelfand and Fomin, 1963; He, 2007).

### Lagrange Multipliers for Constrained Functionals

Suppose one seeks to extremise $\mathcal{J}[y]$ subject to

$$
\mathcal{G}[y]=0.
$$

One forms

$$
\widehat{\mathcal{J}}[y,\lambda]
=\mathcal{J}[y]+\int \lambda(x)\mathcal{G}(x,y,y',\ldots)\,\mathrm{d}x,
$$

where $\lambda$ is an unknown multiplier function. Stationarity with respect to both $y$ and $\lambda$ yields the constrained optimality system. In VIM, the residual equation acts as the constraint and $\lambda$ is selected to minimise error propagation from one iteration to the next.

## Variational Iteration Method for Volterra Problems

### General VIM Structure

Consider a functional equation represented abstractly as

$$
L[y](x)+N[y](x)=g(x),
$$

where $L$ is a linear operator and $N$ is nonlinear (or the remaining linear part). The VIM correction functional is

$$
y_{n+1}(x)=y_n(x)+\int_0^x \lambda(x,t)\big(L[y_n](t)+N[\widetilde{y}_n](t)-g(t)\big)\,\mathrm{d}t.
$$

The notation $\widetilde{y}_n$ indicates restricted variation, i.e.

$$
\delta \widetilde{y}_n=0,
$$

for selected components to simplify multiplier identification.

### Determination of the Lagrange Multiplier

To determine $\lambda$, apply variation to the general VIM update:

$$
\delta y_{n+1}(x)=\delta y_n(x)+\delta\!\int_0^x \lambda(x,t)\big(L[y_n](t)+N[\widetilde{y}_n](t)-g(t)\big)\,\mathrm{d}t.
$$

Restricted variation removes $\delta N[\widetilde y_n]$. Integrating by parts as required by $L$, and enforcing stationarity for arbitrary $\delta y_n$, yields differential and endpoint conditions for $\lambda(x,t)$. Solving these conditions gives an explicit multiplier kernel that is then substituted back into the general VIM update. This step is central: a properly identified multiplier often accelerates convergence and, in linear cases, can recover exact solutions in very few iterations (He, 2007; Wazwaz, 2011).

### Full VIM Algorithm for Volterra Integral Equations

For the nonlinear Volterra model

$$
y(x)=f(x)+\int_0^x K(x,t)\,\Phi(t,y(t))\,\mathrm{d}t,
$$

the practical algorithm is:

1. Choose an initial approximation $y_0(x)$ satisfying known initial or boundary data.
2. If beneficial, differentiate or transform the model into an integro-differential form where a suitable linear operator $L$ is explicit.
3. Construct the correction functional in the general VIM form.
4. Determine $\lambda$ from variational stationarity conditions.
5. Generate iterates $y_{n+1}$ symbolically or numerically.
6. Evaluate residuals

$$
\mathcal{R}_n(x):=y_n(x)-f(x)-\int_0^x K(x,t)\Phi(t,y_n(t))\,\mathrm{d}t.
$$

7. Stop when $\|\mathcal{R}_n\|$ or $\|y_{n+1}-y_n\|$ is below tolerance.

**Remark.** For first-kind equations, direct VIM can be unstable due to ill-posedness. Regularisation or conversion to second-kind structure should precede iteration.

## Worked Examples

This section presents three fully worked examples aligned with the required classes: linear second kind, linear first kind, and nonlinear Volterra equations.

### Example: Linear Volterra Equation of the Second Kind

Solve

$$
y(x)=x+\int_0^x y(t)\,\mathrm{d}t,\qquad y(0)=0.
$$

**Step 1: Convert to a differential equation.**

Differentiate:

$$
y'(x)=1+y(x),\qquad y(0)=0.
$$

**Step 2: Construct the VIM correction functional.**

For the resulting ODE, take

$$
y_{n+1}(x)=y_n(x)+\int_0^x \lambda(t)\big(y_n'(t)-y_n(t)-1\big)\,\mathrm{d}t.
$$

**Step 3: Determine $\lambda(t)$.**

Applying variation with restricted nonlinear part (here all terms are linear):

$$
\delta y_{n+1}(x)
=\delta y_n(x)+\int_0^x \lambda(t)\big(\delta y_n'(t)-\delta y_n(t)\big)\,\mathrm{d}t.
$$

Integrating by parts:

$$
\delta y_{n+1}(x)
=\delta y_n(x)+\lambda(x)\delta y_n(x)-\int_0^x \big(\lambda'(t)+\lambda(t)\big)\delta y_n(t)\,\mathrm{d}t.
$$

Stationarity for arbitrary $\delta y_n$ gives

$$
1+\lambda(x)=0,
$$

$$
\lambda'(t)+\lambda(t)=0.
$$

Solving these conditions:

$$
\lambda(t)=-e^{x-t}.
$$

**Step 4: Iterate from an initial guess.**

Choose $y_0(x)=0$. Then

$$
y_1(x)
=0+\int_0^x \left(-e^{x-t}\right)(-1)\,\mathrm{d}t
=\int_0^x e^{x-t}\,\mathrm{d}t
=e^x-1.
$$

Substituting $y_1$ into the original integral equation verifies exactness immediately:

$$
x+\int_0^x (e^t-1)\,\mathrm{d}t
=x+\big(e^x-1-x\big)
=e^x-1.
$$

Hence

$$
\boxed{y(x)=e^x-1.}
$$

This illustrates that, with an optimal multiplier, VIM can recover the exact second-kind linear solution in a single correction.

### Example: Linear Volterra Equation of the First Kind

Consider

$$
\int_0^x (x-t)y(t)\,\mathrm{d}t=x.
$$

**Step 1: Analyse solvability.**

Taking Laplace transforms:

$$
\mathcal{L}\!\left\{\int_0^x (x-t)y(t)\,\mathrm{d}t\right\}
=\mathcal{L}\{x\}\,Y(s)
=\frac{1}{s^2}Y(s),
$$

while

$$
\mathcal{L}\{x\}=\frac{1}{s^2}.
$$

Therefore

$$
\frac{1}{s^2}Y(s)=\frac{1}{s^2}
\quad\Longrightarrow\quad
Y(s)=1.
$$

In distributional terms,

$$
y(x)=\delta(x),
$$

so the first-kind equation has no classical continuous solution on $[0,a]$.

**Step 2: Regularise to obtain a computable classical problem.**

Introduce a Tikhonov-type regularised model:

$$
\int_0^x (x-t)y_{\varepsilon}(t)\,\mathrm{d}t
=x-\varepsilon y_{\varepsilon}(x),\qquad \varepsilon>0.
$$

Differentiate twice:

$$
\varepsilon y_{\varepsilon}''(x)+y_{\varepsilon}(x)=0.
$$

From the regularised equation:

$$
y_{\varepsilon}(0)=0,
$$

$$
\int_0^x y_{\varepsilon}(t)\,\mathrm{d}t
=1-\varepsilon y_{\varepsilon}'(x)
\;\Longrightarrow\;
y_{\varepsilon}'(0)=\frac{1}{\varepsilon}.
$$

**Step 3: VIM correction functional for the regularised equation.**

Take

$$
y_{n+1}(x)=y_n(x)+\int_0^x \lambda(t)\big(\varepsilon y_n''(t)+y_n(t)\big)\,\mathrm{d}t.
$$

Using restricted variation on $y_n(t)$ inside the non-derivative part for multiplier identification:

$$
\delta y_{n+1}(x)
=\delta y_n(x)+\varepsilon\int_0^x \lambda(t)\delta y_n''(t)\,\mathrm{d}t.
$$

After integrating by parts twice and using fixed initial data at $t=0$, stationarity yields

$$
\lambda(x)=0,
$$

$$
1-\varepsilon \lambda'(x)=0,
$$

$$
\lambda''(t)=0.
$$

Hence

$$
\lambda(t)=\frac{t-x}{\varepsilon}.
$$

**Step 4: Iterative computation.**

Choose an initial function satisfying the initial conditions, for example

$$
y_0(x)=\frac{x}{\varepsilon}.
$$

From the VIM update and multiplier,

$$
y_1(x)
=\frac{x}{\varepsilon}
+\int_0^x \frac{t-x}{\varepsilon}
\left(0+\frac{t}{\varepsilon}\right)\mathrm{d}t
=\frac{x}{\varepsilon}
-\frac{x^3}{6\varepsilon^2}.
$$

Next iterate:

$$
y_2(x)
=\frac{x}{\varepsilon}
-\frac{x^3}{6\varepsilon^2}
+\frac{x^5}{120\varepsilon^3}.
$$

Continuing gives

$$
y_n(x)=\frac{x}{\varepsilon}
-\frac{x^3}{3!\varepsilon^2}
+\frac{x^5}{5!\varepsilon^3}
-\cdots,
$$

which converges to

$$
y_{\varepsilon}(x)=\frac{1}{\sqrt{\varepsilon}}
\sin\!\left(\frac{x}{\sqrt{\varepsilon}}\right).
$$

**Step 5: Interpretation for the original first-kind equation.**

As $\varepsilon\to0^+$, $y_{\varepsilon}$ concentrates near the origin in a distributional sense, consistent with $y=\delta(x)$ obtained from Laplace analysis. Thus VIM provides a convergent classical approximation to the regularised first-kind problem while preserving the correct weak limit of the original equation.

### Example: Nonlinear Volterra Equation

Solve

$$
y(x)=1+\int_0^x y^2(t)\,\mathrm{d}t.
$$

**Step 1: Differential form.**

Differentiate:

$$
y'(x)=y^2(x),\qquad y(0)=1.
$$

The exact solution is known:

$$
y(x)=\frac{1}{1-x},\qquad x<1.
$$

**Step 2: VIM correction functional.**

Construct

$$
y_{n+1}(x)=y_n(x)+\int_0^x \lambda(t)\big(y_n'(t)-y_n^2(t)\big)\,\mathrm{d}t.
$$

Variation gives

$$
\delta y_{n+1}(x)
=\delta y_n(x)+\int_0^x \lambda(t)\delta y_n'(t)\,\mathrm{d}t.
$$

After integration by parts:

$$
\delta y_{n+1}(x)
=\big(1+\lambda(x)\big)\delta y_n(x)-\int_0^x \lambda'(t)\delta y_n(t)\,\mathrm{d}t.
$$

Hence

$$
1+\lambda(x)=0,
$$

$$
\lambda'(t)=0,
$$

so

$$
\lambda(t)=-1.
$$

**Step 3: Iteration.**

Take $y_0(x)=1$.

$$
y_1(x)
=1-\int_0^x (0-1)\,\mathrm{d}t
=1+x.
$$

Next,

$$
y_2(x)
=y_1(x)-\int_0^x \Big(y_1'(t)-y_1^2(t)\Big)\,\mathrm{d}t
=1+x-\int_0^x \Big(1-(1+t)^2\Big)\mathrm{d}t
=1+x+x^2+\frac{x^3}{3}.
$$

For $y_3$, compute

$$
y_2'(t)=1+2t+t^2,\qquad
y_2^2(t)=1+2t+3t^2+\frac{8}{3}t^3+\frac{5}{3}t^4+\frac{2}{3}t^5+\frac{1}{9}t^6,
$$

thus

$$
y_2'(t)-y_2^2(t)
=-2t^2-\frac{8}{3}t^3-\frac{5}{3}t^4-\frac{2}{3}t^5-\frac{1}{9}t^6.
$$

Therefore

$$
y_3(x)
=y_2(x)-\int_0^x\big(y_2'(t)-y_2^2(t)\big)\,\mathrm{d}t
=1+x+x^2+x^3+\frac{8}{15}x^4+\frac{1}{3}x^5+\frac{1}{9}x^6+\frac{1}{63}x^7.
$$

The coefficients progressively approach the geometric-series structure of

$$
\frac{1}{1-x}=1+x+x^2+x^3+x^4+\cdots.
$$

Hence $y_n\to y$ on compact subintervals of $[0,1)$:

$$
\boxed{y(x)=\frac{1}{1-x}.}
$$

## Comparative Remarks on Picard, Laplace, Resolvent, and VIM

The three worked examples demonstrate complementary strengths of established techniques:

1. **Picard iteration** is structurally simple and theoretically transparent for second-kind equations.
2. **Laplace methods** provide exact transforms for convolution kernels and diagnose ill-posedness in first-kind settings.
3. **Resolvent kernels** yield explicit analytical representations where iterated kernels are manageable.
4. **VIM** unifies iterative correction with variational multiplier selection and often accelerates convergence for nonlinear problems.

For robust thesis-level computation, one does not treat these methods as mutually exclusive. Instead, Laplace or resolvent analysis can guide problem conditioning and validation, while VIM acts as the primary constructive engine, particularly when nonlinear terms prevent direct inversion.

## Rigorous Form of a VIM Convergence Argument

Let an iteration be written as

$$
y_{n+1}=\mathcal{V}(y_n),
$$

where $\mathcal{V}$ denotes the VIM correction operator induced by the chosen multiplier. Suppose:

1. there exists a closed convex subset $\mathcal{D}\subset C[0,a]$ such that $\mathcal{V}(\mathcal{D})\subset\mathcal{D}$;
2. for some $q\in(0,1)$,

$$
\|\mathcal{V}(u)-\mathcal{V}(v)\|_{\infty}\le q\|u-v\|_{\infty},
\qquad u,v\in\mathcal{D}.
$$

Then Banach's theorem implies existence of a unique fixed point $y^\ast\in\mathcal{D}$ and

$$
\|y_n-y^\ast\|_{\infty}\le \frac{q^n}{1-q}\|y_1-y_0\|_{\infty}.
$$

In practical VIM analyses, one estimates $q$ from bounds on kernel integrals, Lipschitz constants of nonlinear terms, and multiplier norms. The quality of $\lambda$ directly influences contraction strength and thus convergence speed (He, 2007; Wazwaz, 2011).

## Implications for Volterra VIM Modelling

The theoretical results in this chapter establish four key principles used throughout the remainder of the thesis.

First, kernel structure governs both modelling interpretation and numerical behaviour. Bounded smooth kernels generally support stable second-kind formulations, while singular or nearly degenerate kernels demand tailored treatment.

Secondly, existence and uniqueness are not merely abstract guarantees; they provide the logical basis for iterative computation. A numerically convergent scheme is meaningful only when convergence is directed towards a unique physically relevant solution.

Thirdly, first-kind equations require careful handling. The worked first-kind example shows that data may imply only a distributional solution; direct classical iteration would then be misleading unless regularised.

Fourthly, VIM offers a principled correction mechanism, grounded in variational stationarity, that can be adapted to both linear and nonlinear Volterra models. Correct determination of the Lagrange multiplier is central to performance and must be derived, not guessed.

## Chapter Summary

This chapter has presented the mathematical framework required for Volterra integral-equation analysis and for the application of the Variational Iteration Method. Core topics included kernel classification (symmetric, degenerate, singular), existence and uniqueness in Banach spaces, Picard successive approximation, Laplace-transform methods, resolvent and iterated kernels, and convergence criteria for linear and nonlinear settings (Kress, 1989; Linz, 1985; Wazwaz, 2011). The calculus of variations foundation, via Euler–Lagrange equations and Lagrange multipliers, was then used to derive the VIM correction functional and multiplier determination procedure (Gelfand and Fomin, 1963; He, 2007).

Three complete examples were provided: a linear second-kind equation solved exactly with one VIM correction, a first-kind equation analysed rigorously as distributional and treated through convergent regularised VIM iteration, and a nonlinear equation whose VIM sequence converges towards the exact closed-form solution. These results justify the use of VIM as the principal computational framework in subsequent chapters.
