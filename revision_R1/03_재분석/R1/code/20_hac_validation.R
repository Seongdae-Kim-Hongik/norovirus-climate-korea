suppressPackageStartupMessages({library(mgcv);library(sandwich)})
a<-commandArgs(FALSE);root<-normalizePath(file.path(dirname(sub('^--file=','',a[grepl('^--file=',a)])),'..'));d<-readRDS(file.path(root,'../제출버전_재현/results/baseline_panel.rds'));d$cases<-d$raw_cases
# Independent unpenalized NB score/bread implementation checked against sandwich's GLM method.
g<-gam(cases~period+time_idx+sin52+cos52+avg_temp_lag3+humidity_lag7,data=d,family=nb(),method='ML');theta<-g$family$getTheta(TRUE);m<-glm(cases~period+time_idx+sin52+cos52+avg_temp_lag3+humidity_lag7,data=d,family=MASS::negative.binomial(theta=theta),control=glm.control(maxit=500,epsilon=1e-10))
X<-model.matrix(m);mu<-fitted(m);U<-X*as.numeric((m$y-mu)/(1+mu/theta));B<-solve(crossprod(X,X*as.numeric(mu/(1+mu/theta))));L<-12;M<-crossprod(U)
for(l in 1:L){G<-crossprod(U[(l+1):nrow(U),],U[1:(nrow(U)-l),]);M<-M+(1-l/(L+1))*(G+t(G))}
V<-B%*%M%*%B;ref<-NeweyWest(m,lag=12,prewhite=FALSE,adjust=FALSE);err<-max(abs(V-ref));print(c(err=err,maxref=max(abs(ref)),converged=m$converged));stopifnot(err/max(abs(ref))<1e-5)
# Calendar-gap check: padding omitted observations with zero scores equals pair-by-calendar calculation.
ix<-which(d$year!=2020);tt<-(d$year*52+d$week)[ix];Ug<-U[ix,];M2<-crossprod(Ug)
for(l in 1:L){j<-match(tt-l,tt);ok<-!is.na(j);G<-crossprod(Ug[ok,,drop=FALSE],Ug[j[ok],,drop=FALSE]);M2<-M2+(1-l/(L+1))*(G+t(G))}
Up<-U;Up[-ix,]<-0;M3<-crossprod(Up);for(l in 1:L){G<-crossprod(Up[(l+1):nrow(Up),],Up[1:(nrow(Up)-l),]);M3<-M3+(1-l/(L+1))*(G+t(G))};gaperr<-max(abs(M2-M3))/max(abs(M3));stopifnot(gaperr<1e-10)
write.csv(data.frame(test=c('NB sandwich versus independent package','calendar gaps versus zero padded scores'),error=c(err,gaperr),pass=TRUE),file.path(root,'results/hac_validation.csv'),row.names=FALSE);print(c(err,gaperr))
