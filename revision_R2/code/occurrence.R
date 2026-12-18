# Post hoc weekly occurrence check (Supplementary Table S26, "Any outbreak" rows).
# Binomial GAM of weeks with >=1 reported outbreak; same lag 0-8 temperature terms,
# period interactions, co-exposure smooths, time smooth and harmonics as the count models.
# Run from the package root after 01_baseline.R and 02_panel_check.py: Rscript code/occurrence.R
suppressPackageStartupMessages(library(mgcv))
p <- readRDS("results/baseline_panel.rds"); q <- read.csv("code/R1_1037주_건과명.csv")
stopifnot(nrow(p)==1037, all(p$year==q$year), all(p$week==q$week))
lagv <- function(x,k) if (k==0) x else c(rep(NA,k), head(x,-k))
d <- data.frame(any=as.numeric(q$reports>0), t=seq_len(nrow(p)),
                Later=as.numeric(p$year>2020 | (p$year==2020 & p$week>=9)),
                H7=p$humidity_lag7, M8=p$pm10_lag8, P7=p$precipitation_lag7)
w <- p$week; d$s1 <- sin(2*pi*w/52); d$c1 <- cos(2*pi*w/52); d$s2 <- sin(4*pi*w/52); d$c2 <- cos(4*pi*w/52)
Tn <- paste0("T",0:8); In <- paste0("LT",0:8)
for (k in 0:8) { d[[Tn[k+1]]] <- lagv(p$avg_temp,k); d[[In[k+1]]] <- d$Later*d[[Tn[k+1]]] }
d <- d[complete.cases(d),]
f <- gam(as.formula(paste("any ~ Later +",paste(Tn,collapse="+"),"+",paste(In,collapse="+"),
         "+ s(H7,k=6)+s(M8,k=6)+s(P7,k=6)+s(t,k=30)+s1+c1+s2+c2")), data=d, family=binomial(), method="REML")
hac <- function(S,L){ n<-nrow(S); M<-crossprod(S); for(l in seq_len(L)){ wl<-1-l/(L+1); G<-crossprod(S[(l+1):n,,drop=FALSE],S[1:(n-l),,drop=FALSE]); M<-M+wl*(G+t(G)) }; M }
S <- predict(f,type="lpmatrix")*(d$any-fitted(f)); V <- f$Vp %*% hac(S,12) %*% f$Vp
row <- function(lab,terms){ cc <- as.numeric(names(coef(f)) %in% terms); e <- sum(coef(f)*cc); se <- sqrt(drop(t(cc)%*%V%*%cc))
  data.frame(estimate=lab, odds_ratio=exp(e), lower=exp(e-1.96*se), upper=exp(e+1.96*se), p=2*pnorm(-abs(e/se))) }
z <- rbind(row("Earlier",Tn[1:5]), row("Later",c(Tn[1:5],In[1:5])), row("Later / earlier",In[1:5]))
z$weeks <- nrow(d); z$event_weeks <- sum(d$any)
dir.create("results",showWarnings=FALSE); write.csv(z,"results/occurrence.csv",row.names=FALSE); print(z,digits=4)
