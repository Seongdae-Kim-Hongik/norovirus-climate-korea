# Use the exact data construction and fit specification from r2.R
s=readLines('code/r2.R');eval(parse(text=s[1:(grep('^for[(]y in',s)[1]-1)]))
set.seed(261218)
both=list();beta=c();heat=list()
for(y in c("patients","reports")){
 dd=p;dd$cases=dd[[y]]
 m=gam(cases~period*cb+sin52+cos52+sin26+cos26+s(time_idx,k=30)+humidity_lag7+pm10_lag8+precipitation_lag7,data=dd,family=nb(),method='REML')
 w=as.numeric(names(coef(m))%in%paste0('periodPost:cbv1.l',1:5))
 idx=as.integer(rownames(model.frame(m)))
 U=model.matrix(m)*as.numeric((m$y-fitted(m))/(1+fitted(m)/m$family$getTheta(TRUE)))
 both[[y]]=drop(U%*%m$Vp%*%w);beta[y]=sum(coef(m)*w)
 z=rle(dd$avg_temp>28);dd$hw=as.numeric(rep(z$values&z$lengths>=2,z$lengths))
 for(j in which(dd$hw==1)){
  a=dd;a$cases[j]=NA
  f=gam(cases~hw+sin52+cos52+sin26+cos26+s(time_idx,k=30)+humidity_lag7+pm10_lag8+precipitation_lag7+period,data=a,family=nb(),method='REML')
  heat[[length(heat)+1]]=cbind(outcome=y,year=dd$year[j],week=dd$week[j],count=dd$cases[j],contrast(f,as.numeric(names(coef(f))=='hw'),hac(f,a,12)))
 }
}
out(bind(heat),'heat_week_drop')
rows=list()
for(v in c('patients','reports','paired')){
 x=if(v=='paired')both$patients-both$reports else both[[v]]
 b=if(v=='paired')beta[1]-beta[2] else beta[v]
 for(L in c(12,26,52)){
  n=length(x);se=sqrt(sum(x^2)+2*sum(sapply(seq_len(L),function(k)(1-k/(L+1))*sum(head(x,-k)*tail(x,-k)))))
  # Circular moving block resampling of centred scalar influences, conditional on estimated nuisance parameters
  xx=x-mean(x);S=c(0,cumsum(c(xx,xx)));h=n%/%L;r=n%%L
  err=replicate(9999,{i=sample.int(n,h+1,replace=TRUE);sum(S[i+c(rep(L,h),r)]-S[i])})
  rows[[length(rows)+1]]=data.frame(outcome=v,L=L,ratio=exp(b),lo=exp(b-1.96*se),hi=exp(b+1.96*se),p=2*pnorm(-abs(b/se)),blocklo=exp(b+quantile(err,.025)),blockhi=exp(b+quantile(err,.975)))
 }
}
out(bind(rows),'paired')
v=read.csv('results/contrasts.csv');z=subset(v,L==12&grepl('^phase',spec));z$holm24=p.adjust(z$p,'holm');out(z,'phase_multiplicity')
print(bind(rows));print(summary(z$holm24))
