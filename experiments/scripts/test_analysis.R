source("analysis/common.R")
# Test correct handling of missing observations and arbitrary group order.
x <- matrix(c(1,3,NA,5, 2,NA,4,6),ncol=2)
z <- mean_matrix(x,c(2,2,1,1))
stopifnot(identical(as.numeric(z["2",]),c(2,2)), identical(as.numeric(z["1",]),c(5,5)))
# Pair before averaging. A missing candidate and a missing baseline on different tasks cannot form a pair.
a <- matrix(0,nrow=3,ncol=length(models),dimnames=list(NULL,models))
a[,"gipsLDA_BMA"] <- c(.8,NA,.6); a[,"LDAmod"] <- c(.5,.2,NA)
b <- paired_matrix(a,"accuracy")
stopifnot(isTRUE(all.equal(b[,1],c(.3,NA,NA))), isTRUE(all.equal(paired_matrix(a,"logloss")[,1],c(-.3,NA,NA))))
s <- paired_stats(c(0,0,0),TRUE); stopifnot(s["p_signed_rank"]==1,s["mean_gain"]==0)
# Equal fixed-cell weighting, not n-weighting of the observed DGPs.
cells <- data.frame(scenario="lda",metric="accuracy",contrast="test",mean_gain=c(.1,.3),se=c(.01,.02),n_pairs=c(2,10))
p <- pool_cells(cells,"scenario")
stopifnot(isTRUE(all.equal(p$mean_gain,.2)),isTRUE(all.equal(p$se,sqrt(.01^2+.02^2)/2)),p$n_dgp_pairs==12)
# Verify summary and contrast schema on a toy cell.
k <- data.frame(scenario=rep("lda",3))
y <- matrix(seq_len(30)/30,nrow=3,dimnames=list(NULL,models))
cs <- cell_contrasts(k,list(accuracy=paired_matrix(y,"accuracy")),"scenario")
stopifnot(nrow(cs)==nrow(contrasts),all(c("p_holm","mean_gain","n_pairs") %in% names(cs)),all(cs$n_pairs==3))
message("Analysis helper tests passed.")
